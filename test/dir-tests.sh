#!/bin/bash
# dir-tests.sh — TESTE COM ENTRADA EM DIRETÓRIO no push (08/12/2026; PDDL/SAS: tests/input/<nome>/ com vários arquivos,
# lido pelo run.sh do pacote).
#
#   bash test/dir-tests.sh
#
# O push manda teste como TEXTO (`--rawfile`); num diretório o jq morria ("It's a directory") e o push inteiro saía
# com rc 2. Agora o pkg_to_json pula o diretório (o servidor mantém o dele, e o `moj upload` — o pacote inteiro — é
# quem o muda) e o resto do corpo sai igual. Sem rede: as funções são carregadas com MOJ_CLI_LIB_ONLY=1. A ponta a
# ponta (clone/push/upload contra o router de verdade) foi conferida na bancada local em 08/12/2026. Também: o `moj upload
# --force` manda `drop_dir_tests:true` (o servidor recusa com 409 dir_tests_dropped sem ele) e o `moj clone` avisa.
set -u
CLI="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
chk(){ if eval "$2"; then echo "  ok: $1"; ((pass++)); else echo "  FAIL: $1 :: ${DBG:-}"; ((fail++)); fi; DBG=""; }
MOJ_CLI_LIB_ONLY=1 MOJ_CONFIG_DIR="$T/cfg" source "$CLI/moj" 2>/dev/null
set +e; set +o pipefail
type pkg_to_json >/dev/null 2>&1 || { echo "FAIL: pkg_to_json não carregou (MOJ_CLI_LIB_ONLY)"; exit 1; }

P="$T/p"; mkdir -p "$P/docs" "$P/tests/input" "$P/tests/output" "$P/sols/good"
printf 'Leia.\n\n## Entrada\n\nx\n\n## Saída\n\ny\n' > "$P/docs/enunciado.md"
printf '1\n' > "$P/tests/input/sample1"; printf '1\n' > "$P/tests/output/sample1"
printf '3\n' > "$P/tests/input/t3"; printf '3\n' > "$P/tests/output/t3"
for t in fga mprime; do mkdir -p "$P/tests/input/$t"; printf '(domain %s)\n' $t > "$P/tests/input/$t/domain.pddl"
  printf 'saida %s\n' $t > "$P/tests/output/$t"; done
printf 'a\n' > "$P/author"; printf 'x=1\n' > "$P/conf"; printf 'int main(){}\n' > "$P/sols/good/a.c"
printf '{"id":"col#p","repo":"col","prob":"p","title":"P","format":"md","collections":[],"languages":[],"public":false}' > "$P/.moj-id"

echo "== pkg_to_json com testes em diretório =="
J="$(pkg_to_json "$P" 2>"$T/err")"; rc=$?
DBG="rc=$rc $(head -c 300 "$T/err")"; chk "não morre (rc 0, sem erro do jq)" '[[ $rc == 0 && ! -s "$T/err" ]]'
DBG="$(jq -c '[.tests[]?.name]' <<<"$J" 2>&1)"; chk "tests = só o teste-arquivo (t3)" '[[ "$DBG" == "[\"t3\"]" ]]'
DBG="$(jq -c '[.examples[]?.input]' <<<"$J" 2>&1)"; chk "o exemplo vai normalmente" '[[ "$DBG" == "[\"1\\n\"]" ]]'
DBG="$(jq -r '.tests[0].output' <<<"$J" 2>&1)"; chk "a saída do t3 é a dele" '[[ "$DBG" == 3 ]]'

echo "== exemplo em diretório: não vai (o servidor recusa examples com sample_is_dir) =="
mkdir -p "$P/tests/input/sample2"; printf 'x\n' > "$P/tests/input/sample2/a"; printf 'y\n' > "$P/tests/output/sample2"
J="$(pkg_to_json "$P" 2>"$T/err")"; rc=$?
DBG="rc=$rc $(head -c 300 "$T/err")"; chk "não morre" '[[ $rc == 0 && ! -s "$T/err" ]]'
DBG="$(jq -c '[.examples[]?.input]' <<<"$J" 2>&1)"; chk "examples = só o sample1" '[[ "$DBG" == "[\"1\\n\"]" ]]'

echo "== o aviso do push =="
DBG="$(grep -c 'o push não os leva e o servidor mantém os dele' "$CLI/moj")"; chk "cmd_push avisa (o texto existe uma vez)" '[[ "$DBG" == 1 ]]'

echo "== moj upload: --force confirma apagar os testes em diretório (drop_dir_tests) =="
# só a rede vira stub: o corpo que iria ao /problems/upload fica em arquivo
upbody(){ ( need_login(){ :; }; _base_after_send(){ :; }
            _post_rev(){ cp "$2" "$T/up.json"; echo '{"id":"col#p","sha":"abc"}'; }
            cmd_upload "$@" ) >"$T/up.out" 2>&1; }
rm -f "$T/up.json"; upbody col#p "$P"
DBG="$(cat "$T/up.out")"; chk "sem --force: envia" '[[ -s "$T/up.json" ]]'
DBG="$(jq -c 'del(.tar_b64)' "$T/up.json" 2>&1)"; chk "sem --force: sem drop_dir_tests" '[[ "$(jq -r "has(\"drop_dir_tests\")" "$T/up.json")" == false ]]'
rm -f "$T/up.json"; upbody col#p "$P" --force
DBG="$(jq -c 'del(.tar_b64)' "$T/up.json" 2>&1)"; chk "com --force: drop_dir_tests:true" '[[ "$(jq -r .drop_dir_tests "$T/up.json")" == true ]]'
rm -f "$T/up.json"; upbody col#p "$P" --force --overwrite
DBG="$(jq -c 'del(.tar_b64)' "$T/up.json" 2>&1)"; chk "--force --overwrite: os dois campos" '[[ "$(jq -c "[.force, .drop_dir_tests]" "$T/up.json")" == "[true,true]" ]]'

echo "== moj clone avisa os testes em diretório que não traz =="
clone_out(){ ( need_login(){ :; }; pkg_base_save(){ :; }; json_to_pkg(){ mkdir -p "$2"; }
               api_get_to_file(){ printf '%s' "$SRCJ" > "$2"; }
               cd "$T" && cmd_clone col#p "cl$1" ) 2>&1; }
SRCJ='{"editable":true,"tests":[],"tests_dirs":["fga","mprime"]}'; DBG="$(clone_out 1)"
chk "com tests_dirs: avisa com a contagem e os nomes" '[[ "$DBG" == *"2 (fga, mprime)"* && "$DBG" == *"moj upload"* ]]'
SRCJ='{"editable":true,"tests":[],"tests_dirs":["a","b","c","d","e","f"]}'; DBG="$(clone_out 2)"
chk "mais de 5: corta com …" '[[ "$DBG" == *"6 (a, b, c, d, e, …)"* ]]'
SRCJ='{"editable":true,"tests":[]}'; DBG="$(clone_out 3)"
chk "servidor antigo (sem o campo) ou sem diretório: calado" '[[ "$DBG" != *"diretório"* ]]'

echo "RESULT: $pass passed, $fail failed"
(( fail == 0 ))

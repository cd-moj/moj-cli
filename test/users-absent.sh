#!/bin/bash
# users-absent.sh — `moj-contest -c <cid> users absent [--apply] [--undo LOTE]` (12/11/2026): desclassificar QUEM NÃO
# LOGOU, em lote (/contest/admin/absent-disqualify). curl FALSO no PATH (molde de test/users-add-colon.sh):
#   · sem --apply = a prévia, e nenhum POST;
#   · --apply pede "sim" e manda o plan_id da prévia; "não" = abortado sem POST; 409 plan_changed = mensagem e rc≠0;
#   · prévia sem candidato + --apply = "ninguém a desclassificar", sem POST;
#   · --undo LOTE manda {action:"undo", batch}.
set -u
CLI="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
chk(){ if eval "$2"; then echo "  ok: $1"; ((pass++)); else echo "  FAIL: $1 :: $(cat "$T/err" "$T/out" 2>/dev/null | head -c 400)"; ((fail++)); fi; }
mkdir -p "$T/bin" "$T/cfg" "$T/work"; printf 'tok-treino' > "$T/cfg/token-treino"; printf 'tok-nc' > "$T/cfg/token-nc"
cat > "$T/bin/curl" <<'CURL'
#!/bin/bash
out=""; url=""; want_code=0; data=""; hdr=""; meth=GET
while [[ $# -gt 0 ]]; do case "$1" in -o) out="$2"; shift 2;; -w) want_code=1; shift 2;; -D) hdr="$2"; shift 2;;
  --data-binary) data="$2"; meth=POST; shift 2;; -d|--data) data="$2"; meth=POST; shift 2;; -X) meth="$2"; shift 2;;
  -H|-A|--max-time|-m) shift 2;; http*) url="$1"; shift;; *) shift;; esac; done
[[ -n "$hdr" ]] && : > "$hdr"
if [[ "$data" == @- ]]; then cat > "$FAKE/body.json"; elif [[ "$data" == @* ]]; then cp "${data#@}" "$FAKE/body.json"; elif [[ -n "$data" ]]; then printf '%s' "$data" > "$FAKE/body.json"; fi
code=200
case "$url" in
  */contest/admin/absent-disqualify*)
    if [[ "$meth" == GET ]]; then body="$(cat "$FAKE/preview.json")"
    else echo "$meth $(cat "$FAKE/body.json")" >> "$FAKE/posts.log"
      case "$(jq -r .action "$FAKE/body.json")" in
        apply) if [[ -e "$FAKE/plan-changed" ]]; then code=409; body='{"success":false,"error":{"message":"A lista mudou","code":"plan_changed"}}'
               else body='{"success":true,"batch":"adq0123456789","count":2,"batches":[]}'; fi;;
        undo) body="$(jq -cn --arg b "$(jq -r .batch "$FAKE/body.json")" '{success:true, batch:$b, restored:2, batches:[]}')";;
      esac
    fi;;
  *) body='{"success":true}';;
esac
if [[ -n "$out" ]]; then printf '%s' "$body" > "$out"; else printf '%s' "$body"; fi
(( want_code )) && printf '%s' "$code"
exit 0
CURL
chmod +x "$T/bin/curl"
BIN="$CLI/dist/moj-contest"; [[ -x "$BIN" ]] || BIN="$CLI/moj-contest"
echo "usando: $BIN"
export FAKE="$T"
prev(){ # <n candidatos>
  jq -cn --argjson n "$1" '{success:true, preview:{window:{from:1794066600, to:1794088800}, live:false,
    counts:{teams:10, logged:7, with_subs:6, already_dq:0, absent:($n + 1), kept_classified:1, candidates:$n},
    candidates:([range(0; $n)] | map({login:("t\(.)"), name:("Time \(.)"), univ:"", region:"Norte", last_login:null})),
    kept_classified:[{login:"tc", name:"Classificado", region:"Sul", via:"p1", stage:"pda"}], plan_id:"pid-abc"},
    batches:[{id:"adq9999999999", at:1794000000, by:"nc.admin", count:3, window:{from:0,to:1}, undone_at:null, undone_by:null}]}' > "$T/preview.json"; }
run(){ rm -f "$T/body.json"; ( cd "$T/work" && PATH="$T/bin:$PATH" MOJ_CONFIG_DIR="$T/cfg" MOJ_UA_FILE=/nonexistent bash "$BIN" "$@" <"$T/stdin" >"$T/out" 2>"$T/err" ); echo $? > "$T/rc"; }
: > "$T/posts.log"; echo "" > "$T/stdin"

prev 2
run -c nc users absent
chk "prévia: janela, contagens, os 2 candidatos e quem fica" '[[ "$(cat "$T/rc")" == 0 ]] && grep -q "janela de login:" "$T/out" && grep -q "10 time(s) · 7 logaram · 6 com submissão" "$T/out" && grep -q "^  t0	Time 0	Norte	último login: nunca" "$T/out" && grep -q "ficam por estarem classificados: tc (p1)" "$T/out"'
chk "…mostra os lotes e diz que nada foi gravado"          'grep -q "adq9999999999" "$T/out" && grep -q "prévia — nada foi gravado" "$T/out"'
chk "…nenhum POST"                                          '[[ ! -s "$T/posts.log" ]]'

echo "nao" > "$T/stdin"; run -c nc users absent --apply
chk "--apply com 'nao': abortado, sem POST"                 '[[ "$(cat "$T/rc")" != 0 ]] && grep -q "abortado" "$T/err" && [[ ! -s "$T/posts.log" ]]'

echo "sim" > "$T/stdin"; run -c nc users absent --apply
chk "--apply com 'sim': manda o plan_id da prévia"          '[[ "$(cat "$T/rc")" == 0 ]] && grep -q "\"action\":\"apply\"" "$T/posts.log" && grep -q "\"plan_id\":\"pid-abc\"" "$T/posts.log"'
chk "…mostra o lote e como desfazer"                        'grep -q "desclassificados: 2 time(s) no lote adq0123456789" "$T/out" && grep -q "users absent --undo adq0123456789" "$T/out"'

: > "$T/posts.log"; touch "$T/plan-changed"; run -c nc users absent --apply
chk "409 plan_changed: avisa e sai com erro"                '[[ "$(cat "$T/rc")" != 0 ]] && grep -q "a lista MUDOU" "$T/err"'
rm -f "$T/plan-changed"

: > "$T/posts.log"; prev 0; run -c nc users absent --apply
chk "sem candidato: ninguém a desclassificar, sem POST"     '[[ "$(cat "$T/rc")" == 0 ]] && grep -q "ninguém a desclassificar" "$T/out" && [[ ! -s "$T/posts.log" ]]'

run -c nc users absent --undo adq0123456789
chk "--undo: manda o lote e mostra quantos voltaram"        '[[ "$(cat "$T/rc")" == 0 ]] && grep -q "\"action\":\"undo\",\"batch\":\"adq0123456789\"" "$T/posts.log" && grep -q "2 time(s) voltaram ao placar" "$T/out"'
run -c nc users absent --undo
chk "--undo sem lote: erro claro"                           '[[ "$(cat "$T/rc")" != 0 ]] && grep -q "espera o id do lote" "$T/err"'

prev 2; run -c nc --json users absent
chk "--json: a prévia crua"                                 '[[ "$(jq -r .preview.plan_id "$T/out" 2>/dev/null)" == pid-abc ]]'
echo ""; echo "RESULT: $pass passed, $fail failed"; exit $(( fail>0?1:0 ))

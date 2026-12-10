#!/bin/bash
# logout.sh — o `logout` das três CLIs encerra a sessão NO SERVIDOR (POST /auth/logout, o "Sair" da web) e não só
# apaga o token local (08/12/2026: a sessão do MOJ não expira por tempo e continuava valendo para quem tivesse o
# arquivo — máquina de laboratório).
#
#   bash test/logout.sh
#
# curl FALSO no PATH (molde de test/push-exit.sh); o código da rota vem de FAKE_LOGOUT. Afirma:
#   · moj, moj-comp e moj-contest mandam POST /auth/logout?contest=<c> com o token pelo header-file (-H @arquivo,
#     nunca no argv) e apagam o token daquele contest — os outros ficam;
#   · o moj-comp fala com o endereço da prova (<cid>.<host>) e não mexe na fila offline;
#   · sem rede (000) ou com 5xx: apaga a sessão local assim mesmo, avisa no stderr e sai com 0;
#   · sem sessão aberta: nenhum pedido e diz que não havia sessão.
# Roda nos artefatos dist/ se existirem, senão no repo.
set -u
CLI="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
chk(){ if eval "$2"; then echo "  ok: $1"; ((pass++)); else echo "  FAIL: $1 :: rc=$(cat "$T/rc") out=$(head -c 300 "$T/out") err=$(head -c 300 "$T/err") log=$(head -c 300 "$T/log")"; ((fail++)); fi; }
mkdir -p "$T/bin"
cat > "$T/bin/curl" <<'CURL'
#!/bin/bash
out=""; url=""; method=GET; want_code=0; hdrs=()
while [[ $# -gt 0 ]]; do case "$1" in -o) out="$2"; shift 2;; -D) shift 2;; -w) want_code=1; shift 2;;
  -X) method="$2"; shift 2;; -H) hdrs+=("$2"); shift 2;; -A|--max-time|--data-binary|-d) shift 2;; http*) url="$1"; shift;; *) shift;; esac; done
hf=""; for h in "${hdrs[@]}"; do [[ "$h" == @* ]] && hf="$(cat "${h#@}")"; done
printf '%s %s | %s | %s\n' "$method" "$url" "$hf" "${hdrs[*]}" >> "$FAKE_LOG"
code="${FAKE_LOGOUT:-200}"
[[ "$code" == 000 ]] && { (( want_code )) && printf '000'; exit 7; }
[[ -n "$out" && "$out" != /dev/null ]] && printf '{"success":true,"logged_out":true}' > "$out"
(( want_code )) && printf '%s' "$code"
exit 0
CURL
chmod +x "$T/bin/curl"
tool(){ local b="$CLI/dist/$1"; [[ -x "$b" ]] || b="$CLI/$1"; printf '%s' "$b"; }
echo "usando: $(tool moj) $(tool moj-comp) $(tool moj-contest)"
# run <tool> <args…> — com FAKE_LOGOUT e MOJ_CONTEST vindos do ambiente do chamador
run(){ local t="$1"; shift; : > "$T/log"
  ( env PATH="$T/bin:$PATH" MOJ_CONFIG_DIR="$T/cfg" MOJ_URL=https://moj.naquadah.com.br FAKE_LOG="$T/log" \
      bash "$(tool "$t")" "$@" 2>"$T/err" >"$T/out" ); echo $? > "$T/rc"; }
rc(){ cat "$T/rc"; }
calls(){ grep -c . "$T/log"; }
login(){ mkdir -p "$T/cfg"; chmod 700 "$T/cfg"; printf 'tok-%s' "$1" > "$T/cfg/token-$1"; }

echo "== moj: encerra no servidor"
rm -rf "$T/cfg"; login treino; login prova1
export FAKE_LOGOUT=200; unset MOJ_CONTEST
run moj logout
chk "rc 0 e diz que encerrou no servidor" '[[ $(rc) == 0 ]] && grep -q "encerrada no servidor" "$T/out"'
chk "um POST /auth/logout?contest=treino no site principal" \
    '[[ $(calls) == 1 ]] && grep -q "^POST https://moj.naquadah.com.br/api/v1/auth/logout?contest=treino " "$T/log"'
chk "o token vai pelo header-file, nunca no argv" \
    'grep -q "| Authorization: Bearer tok-treino |" "$T/log" && ! cut -d"|" -f4- "$T/log" | grep -q "tok-treino"'
chk "token do treino apagado, o do prova1 fica" '[[ ! -e "$T/cfg/token-treino" && ! -e "$T/cfg/hdr-treino" && -f "$T/cfg/token-prova1" ]]'

echo "== moj: sem sessão"
run moj logout
chk "nenhum pedido e diz que não havia sessão" '[[ $(rc) == 0 && $(calls) == 0 ]] && grep -q "não havia sessão" "$T/out"'

echo "== moj: token legado (só ~/.config/moj/token)"
rm -rf "$T/cfg"; mkdir -p "$T/cfg"; printf 'tok-velho' > "$T/cfg/token"
run moj logout
chk "o legado também encerra no servidor e sai" \
    '[[ $(rc) == 0 ]] && grep -q "Bearer tok-velho" "$T/log" && [[ ! -e "$T/cfg/token" && ! -e "$T/cfg/hdr" ]]'

echo "== moj-comp: endereço da prova e fila offline"
rm -rf "$T/cfg"; login prova1; mkdir -p "$T/cfg/comp-prova1/outbox"; printf x > "$T/cfg/comp-prova1/outbox/s1.json"
export MOJ_CONTEST=prova1
run moj-comp logout
chk "rc 0 e POST no subdomínio da prova" \
    '[[ $(rc) == 0 ]] && grep -q "^POST https://prova1.moj.naquadah.com.br/api/v1/auth/logout?contest=prova1 " "$T/log"'
chk "token da prova apagado" '[[ ! -e "$T/cfg/token-prova1" ]]'
chk "a fila offline não é tocada" '[[ -f "$T/cfg/comp-prova1/outbox/s1.json" ]]'

echo "== moj-contest: contest pelo argumento"
rm -rf "$T/cfg"; login prova1; login prova2; unset MOJ_CONTEST
run moj-contest logout prova2
chk "rc 0, POST com contest=prova2 e o token de prova2" \
    '[[ $(rc) == 0 ]] && grep -q "auth/logout?contest=prova2 | Authorization: Bearer tok-prova2" "$T/log"'
chk "só o token de prova2 sai" '[[ ! -e "$T/cfg/token-prova2" && -f "$T/cfg/token-prova1" ]]'

echo "== sem rede e servidor com erro: sai daqui assim mesmo, com aviso"
for c in 000 500; do
  rm -rf "$T/cfg"; login treino; export FAKE_LOGOUT=$c
  run moj logout
  chk "HTTP $c: rc 0, token apagado, aviso no stderr e 'só nesta máquina'" \
      '[[ $(rc) == 0 && ! -e "$T/cfg/token-treino" ]] && grep -q "não consegui encerrar a sessão no servidor (HTTP '"$c"')" "$T/err" && grep -q "só nesta máquina" "$T/out"'
done
unset FAKE_LOGOUT

echo "RESULT: $pass passed, $fail failed"
(( fail == 0 ))

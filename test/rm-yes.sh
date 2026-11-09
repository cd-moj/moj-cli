#!/bin/bash
# rm-yes.sh — `moj rm <id> --yes` (09/11/2026, pedido do Roberto p/ o rbx): sem tty, o --yes apaga sem perguntar;
# sem --yes, sem tty, a confirmação não bate e nada é apagado. curl FALSO no PATH (molde de test/access-refused.sh).
set -u
CLI="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
chk(){ if eval "$2"; then echo "  ok: $1"; ((pass++)); else echo "  FAIL: $1 :: $(cat "$T/err" "$T/out" 2>/dev/null | head -c 300)"; ((fail++)); fi; }
mkdir -p "$T/bin" "$T/cfg" "$T/work"; printf 'tok' > "$T/cfg/token"; printf 'tok' > "$T/cfg/token-treino"
cat > "$T/bin/curl" <<'CURL'
#!/bin/bash
out=""; url=""; data=""; want_code=0
while [[ $# -gt 0 ]]; do case "$1" in -o) out="$2"; shift 2;; -w) want_code=1; shift 2;; --data-binary|-d) data="$2"; shift 2;; -D|-H|-A|-X|--max-time) shift 2;; http*) url="$1"; shift;; *) shift;; esac; done
printf '%s %s\n' "$url" "$data" >> "$FAKE/urls"
body='{"success":true,"id":"apc#velho"}'
if [[ -n "$out" ]]; then printf '%s' "$body" > "$out"; else printf '%s' "$body"; fi
(( want_code )) && printf '200'
exit 0
CURL
chmod +x "$T/bin/curl"
BIN="$CLI/dist/moj"; [[ -x "$BIN" ]] || BIN="$CLI/moj"
export FAKE="$T"
run(){ rm -f "$T/urls"; ( cd "$T/work" && PATH="$T/bin:$PATH" MOJ_CONFIG_DIR="$T/cfg" MOJ_UA_FILE=/nonexistent setsid bash "$BIN" "$@" </dev/null >"$T/out" 2>"$T/err" ); echo $? > "$T/rc"; }
run rm 'apc#velho' --yes
chk "--yes: rc 0, sem pergunta"            '[[ "$(cat "$T/rc")" == 0 ]] && ! grep -q "repita o id" "$T/out"'
chk "--yes: chama /problems/delete" 'grep -q "/problems/delete" "$T/urls" && grep -q "removido: apc#velho" "$T/out"'
run rm -y 'apc#velho'
chk "-y antes do id também vale"           '[[ "$(cat "$T/rc")" == 0 ]] && grep -q "/problems/delete" "$T/urls"'
run rm 'apc#velho'
chk "sem --yes e sem tty: nada é apagado"   '[[ "$(cat "$T/rc")" != 0 ]] && ! grep -q "/problems/delete" "$T/urls" 2>/dev/null'
chk "…e a mensagem sugere --yes"           'grep -q "use --yes" "$T/err" "$T/out"'
run rm 'apc#velho' --force
chk "opção desconhecida recusa"            '[[ "$(cat "$T/rc")" != 0 ]] && grep -q "opção desconhecida" "$T/err" "$T/out"'
echo; echo "RESULT: $pass passed, $fail failed"; (( fail == 0 ))

#!/bin/bash
# calibrate-reuse.sh — `moj calibrate --reuse` (calibração INCREMENTAL, opt-in, 10/11/2026): o pedido leva reuse:true;
# sem a opção, não leva (o padrão é rodar tudo). curl falso que guarda o corpo do POST.
#   bash test/calibrate-reuse.sh
set -u
CLI="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
chk(){ if eval "$2"; then echo "  ok: $1"; ((pass++)); else echo "  FAIL: $1 :: $(head -c 300 "$T/err") | $(cat "$T/body" 2>/dev/null)"; ((fail++)); fi; }
mkdir -p "$T/bin" "$T/cfg"; printf 'tok' > "$T/cfg/token-treino"
cat > "$T/bin/curl" <<'EOC'
#!/bin/bash
out=""; data=0; url=""
while (($#)); do case "$1" in -o) out="$2"; shift;; --data-binary) [[ "$2" == @- ]] && data=1; shift;; http*) url="$1";; esac; shift; done
(( data )) && cat > "$FAKE_BODY"
case "$url" in
  */request-calibration*) b="$(jq -c '{success:true, action:"calibrate", id:.id, reqid:"r1", status:"queued", reuse:(.reuse == true)}' "$FAKE_BODY")";;
  *) b='{"success":true}';;
esac
[[ -n "$out" ]] && printf '%s' "$b" > "$out"
echo -n 200
EOC
chmod +x "$T/bin/curl"
run(){ rm -f "$T/body"; FAKE_BODY="$T/body" PATH="$T/bin:$PATH" MOJ_CONFIG_DIR="$T/cfg" MOJ_UA_FILE=/nonexistent \
  bash "$BIN" calibrate 'col#pa' "$@" >"$T/out" 2>"$T/err"; echo $?; }
for BIN in "$CLI/moj" "$CLI/dist/moj"; do
  [[ -x "$BIN" ]] || continue
  echo "== $BIN =="
  chk "sem --reuse: o pedido NÃO leva reuse"           '[[ "$(run)" == 0 ]] && [[ "$(jq -c . "$T/body")" == "{\"id\":\"col#pa\"}" ]]'
  chk "com --reuse: reuse:true"                       '[[ "$(run --reuse)" == 0 ]] && [[ "$(jq -c . "$T/body")" == "{\"id\":\"col#pa\",\"reuse\":true}" ]]'
  chk "…e a saída diz que reaproveita"                'grep -q "reaproveitando o que não mudou" "$T/out"'
  chk "--reaproveitar é o mesmo"                      '[[ "$(run --reaproveitar)" == 0 ]] && jq -e ".reuse == true" "$T/body" >/dev/null'
done
echo ""; echo "RESULT: $pass passed, $fail failed"; exit $(( fail>0?1:0 ))

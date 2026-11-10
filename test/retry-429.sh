#!/bin/bash
# retry-429.sh — 429 do NGINX (zona de limite do /problems/*, 10/11/2026) é repetido pela CLI; 429 da API (JSON) não.
#   bash test/retry-429.sh
# curl falso: as primeiras FAKE_429 chamadas respondem 429 com corpo HTML (o do nginx), depois 200.
set -u
CLI="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
chk(){ if eval "$2"; then echo "  ok: $1"; ((pass++)); else echo "  FAIL: $1 :: $(head -c 300 "$T/err")"; ((fail++)); fi; }
mkdir -p "$T/bin" "$T/cfg"; printf 'tok' > "$T/cfg/token-treino"
cat > "$T/bin/curl" <<'EOC'
#!/bin/bash
out=""; while (($#)); do case "$1" in -o) out="$2"; shift;; esac; shift; done
n=$(( $(cat "$FAKE_CNT" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$FAKE_CNT"
if (( n <= FAKE_429 )); then
  if [[ -n "${FAKE_JSON:-}" ]]; then b='{"success":false,"error":{"message":"ocupado","code":"busy"}}'
  else b='<html><head><title>429 Too Many Requests</title></head><body>nginx</body></html>'; fi
  [[ -n "$out" ]] && printf '%s' "$b" > "$out"; echo -n 429; exit 0
fi
[[ -n "$out" ]] && printf '{"success":true,"login":"alice","contest":"treino","problems":[{"id":"col#pa","public":true,"title":"PA"}]}' > "$out"
echo -n 200
EOC
chmod +x "$T/bin/curl"
run(){ rm -f "$T/cnt"; FAKE_CNT="$T/cnt" FAKE_429="$1" FAKE_JSON="${2:-}" MOJ_RETRY_429="${3:-4}" PATH="$T/bin:$PATH" \
  MOJ_NO_CACHE=1 MOJ_CONFIG_DIR="$T/cfg" MOJ_UA_FILE=/nonexistent bash "$BIN" ${CMD:-ls} >"$T/out" 2>"$T/err"; echo $?; }
for BIN in "$CLI/moj" "$CLI/dist/moj"; do
  [[ -x "$BIN" ]] || continue
  echo "== $BIN =="
  chk "autoria (moj ls): 2 × 429 do nginx e depois 200, o comando passa" '[[ "$(run 2)" == 0 ]] && grep -q "col#pa" "$T/out" && [[ "$(cat "$T/cnt")" == 3 ]]'
  chk "fora da autoria (whoami → /auth/status): o 429 do nginx NÃO repete" '[[ "$(CMD=whoami run 2)" != 0 ]] && [[ "$(cat "$T/cnt")" == 1 ]]'
  chk "429 do nginx além do teto: falha com 429"         '[[ "$(run 9 "" 1)" != 0 ]] && [[ "$(cat "$T/cnt")" == 2 ]] && grep -q 429 "$T/err"'
  chk "429 da API (JSON): NÃO repete, mostra a mensagem" '[[ "$(run 1 json)" != 0 ]] && [[ "$(cat "$T/cnt")" == 1 ]] && grep -q ocupado "$T/err"'
done
echo ""; echo "RESULT: $pass passed, $fail failed"; exit $(( fail>0?1:0 ))

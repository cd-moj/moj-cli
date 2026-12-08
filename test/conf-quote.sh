#!/bin/bash
# conf-quote.sh — o conf do pacote é SOURCEADO no juiz (08/12/2026, migração do acervo do ribas.admin).
#
#   bash test/conf-quote.sh
#
# O `conf_get` tira as aspas e o `conf_set` gravava `chave=valor` cru: Enter no `moj edit → 8 → 1` com
# TLMOD[calibrafactor]=".05 + 1" virava `TLMOD[calibrafactor]=.05 + 1` — no `source` do juiz o `+` roda como comando, a
# chave some e o TL cai no 1,35. Agora valor com espaço vai entre aspas, e a linha com o MESMO valor fica byte a byte
# (outros bytes = outro tl-checksum = recalibração). Oráculo: o `source` do bash, como o juiz faz. Sem rede.
set -u
CLI="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
chk(){ if eval "$2"; then echo "  ok: $1"; ((pass++)); else echo "  FAIL: $1 :: ${DBG:-}"; ((fail++)); fi; DBG=""; }
MOJ_CLI_LIB_ONLY=1 MOJ_CONFIG_DIR="$T/cfg" source "$CLI/moj" 2>/dev/null
set +e; set +o pipefail
type conf_set >/dev/null 2>&1 || { echo "FAIL: conf_set não carregou (MOJ_CLI_LIB_ONLY)"; exit 1; }
judge(){ ( declare -A TLMOD; source "$T/conf" 2>/dev/null; printf '%s' "${TLMOD[calibrafactor]:-}" ); }

echo "== Enter no moj edit (o valor de sempre volta) =="
for line in 'TLMOD[calibrafactor]=".05 + 1"' "TLMOD[calibrafactor]='2 + 0.1'" 'TLMOD[calibrafactor]=.05+1' 'TLMOD[calibrafactor]=1.35'; do
  printf 'CALIBRATIONTL=5\n%s\nX=1\n' "$line" > "$T/conf"; before="$(cat "$T/conf")"; want="$(judge)"
  conf_set "$T" 'TLMOD[calibrafactor]' "$(conf_get "$T" 'TLMOD[calibrafactor]')"
  DBG="$(cat "$T/conf")"; chk "byte a byte: $line" '[[ "$(cat "$T/conf")" == "$before" ]]'
  DBG="juiz: [$(judge)] queria [$want]"; chk "o juiz lê o mesmo fator: $line" '[[ "$(judge)" == "$want" && -n "$want" ]]'
done

echo "== valor NOVO com espaço =="
printf 'TLMOD[calibrafactor]=1.35\n' > "$T/conf"; conf_set "$T" 'TLMOD[calibrafactor]' '2 + 0.5'
DBG="$(cat "$T/conf")"; chk "sai entre aspas" '[[ "$(cat "$T/conf")" == "TLMOD[calibrafactor]=\"2 + 0.5\"" ]]'
DBG="$(judge)"; chk "o juiz lê \"2 + 0.5\"" '[[ "$(judge)" == "2 + 0.5" ]]'
printf 'A=1\n' > "$T/conf"; conf_set "$T" 'TLMOD[calibrafactor]' '1 + 1.35'
DBG="$(cat "$T/conf")"; chk "chave nova com espaço também" 'grep -qx "TLMOD\[calibrafactor\]=\"1 + 1.35\"" "$T/conf"'
conf_set "$T" 'TLMOD[calibrafactor]' ''
DBG="$(cat "$T/conf")"; chk "vazio apaga a linha (como antes)" '! grep -q calibrafactor "$T/conf" && grep -qx "A=1" "$T/conf"'
printf 'CALIBRATIONTL=5\n' > "$T/conf"; conf_set "$T" CALIBRATIONTL 7
DBG="$(cat "$T/conf")"; chk "valor simples sem aspas (como antes)" '[[ "$(cat "$T/conf")" == "CALIBRATIONTL=7" ]]'

echo "RESULT: $pass passed, $fail failed"
(( fail == 0 ))

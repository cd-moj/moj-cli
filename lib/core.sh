# moj-cli/lib/core.sh — núcleo COMPARTILHADO das CLIs do MOJ (moj, moj-contest, camadas
# futuras). SOURCED pelos scripts no repo (dev) e EMBUTIDO nos artefatos de 1 arquivo pelo
# mkdist.sh (instalação por curl continua de arquivo único) — por isso SEM shebang e SEM set.
#
# Config por ambiente: MOJ_URL (default https://moj.naquadah.com.br), MOJ_CONTEST (contest da
# sessão; default treino), MOJ_CONFIG_DIR, MOJ_HOST (header Host p/ teste local), MOJ_NO_CACHE,
# MOJ_UA_FILE (default /etc/moj/user-agent — o UA do navegador da máquina de prova) e
# MOJ_USER_AGENT (força o UA base). Ver o bloco USER-AGENT abaixo.
# O chamador pode definir MOJ_TOOL (nome exibido nos erros) ANTES de sourcear.
#
# TOKEN POR CONTEST: $CFG/token-<contest> — o moj-contest loga em vários contests sem
# atropelar a sessão do treino. Fallback legado: $CFG/token (só p/ treino; zero migração).

MOJ_TOOL="${MOJ_TOOL:-moj}"
# carimbo de build: "dev" no repo; o mkdist.sh troca pelo <git-short>-<data> nos artefatos
# distribuídos (é o que `moj version`/`doctor` comparam com o /moj.build do servidor)
MOJ_CLI_BUILD="dev"
die(){ printf '%s: %s\n' "$MOJ_TOOL" "$*" >&2; exit 1; }
# bash>=4 ANTES de qualquer bashismo (mapfile, read -i, ${x^^}): o /bin/bash do macOS é 3.2
[ "${BASH_VERSINFO[0]:-0}" -ge 4 ] || die "preciso de bash >= 4 (macOS: brew install bash e rode com ele)"
MOJ_URL="${MOJ_URL:-https://moj.naquadah.com.br}"
CONTEST="${MOJ_CONTEST:-treino}"
CFG="${MOJ_CONFIG_DIR:-$HOME/.config/moj}"
ED="${EDITOR:-${VISUAL:-}}"; [[ -n "$ED" ]] || { command -v nano >/dev/null && ED=nano || ED=vi; }
HDR=(); [[ -n "${MOJ_HOST:-}" ]] && HDR=(-H "Host: $MOJ_HOST")
# USER-AGENT — duas funções: (1) identificar a CLI (o servidor separa pedidos web × CLI no
# relatório de sessões/submissões) e (2) na MÁQUINA DE PROVA, carregar o MESMO User-Agent do
# navegador da imagem da sede — é ele que passa no gate de UA por sede e que dá a CHAVE DE
# MÁQUINA (MLinux/<imagem>/<machine_id>/<boot_id>): browser e CLI na mesma máquina viram a mesma
# sessão-máquina, e a sessão única não derruba uma pela outra. A imagem grava o UA em
# /etc/moj/user-agent (1ª linha; MOJ_UA_FILE muda o caminho); MOJ_USER_AGENT força um valor.
# Sem nada disso a CLI se apresenta só como "<tool>/<build>" — e um contest com gate a barra
# (403 ua_gate), de propósito: fora da máquina de prova ninguém entra.
_moj_base_ua(){
  if [[ -n "${MOJ_USER_AGENT:-}" ]]; then printf '%s' "$MOJ_USER_AGENT"; return 0; fi
  local f="${MOJ_UA_FILE:-/etc/moj/user-agent}"
  [[ -r "$f" ]] && head -n1 "$f" 2>/dev/null | tr -d '\r\n'
  return 0
}
MOJ_UA_BASE="$(_moj_base_ua)"
# o nome da ferramenta no UA sai do PRÓPRIO script (BASH_SOURCE[-1]): no artefato de 1 arquivo a
# lib está embutida ANTES do `MOJ_TOOL=<tool>` do script, e "moj-comp" viraria "moj" aqui.
_ua_tool="$(basename -- "${BASH_SOURCE[-1]:-$0}")"
case "$_ua_tool" in moj|moj-comp|moj-contest|moj-judges) ;; *) _ua_tool="${MOJ_TOOL:-moj}";; esac
MOJ_UA="${MOJ_UA_BASE:+$MOJ_UA_BASE }$_ua_tool/$MOJ_CLI_BUILD"
HDR+=(-A "$MOJ_UA")
have(){ command -v "$1" >/dev/null 2>&1; }

# ---- O ENDEREÇO DO CONTEST (16/10/2026) -----------------------------------------------------
# TIME só entra pelo subdomínio do contest — https://<cid>.moj.naquadah.com.br —, e o servidor recusa a sessão de time
# fora dele (403 host_required). MOJ_BASE_URL = o site principal (o MOJ_URL sem um rótulo de contest na frente): o
# treino e as ferramentas de autor/admin seguem nele.
_moj_url_host(){ local r="${1#*://}"; printf '%s' "${r%%/*}"; }        # host[:porta] de uma URL
_moj_is_base(){ [[ "${1%%:*}" =~ ^(new)?moj\. ]]; }                    # moj.* / newmoj.* (a porta não conta)
MOJ_BASE_URL="${MOJ_URL%/}"
_mh="$(_moj_url_host "$MOJ_BASE_URL")"
[[ "$_mh" =~ ^[a-z0-9][a-z0-9_-]*\.((new)?moj\..*)$ ]] && MOJ_BASE_URL="${MOJ_BASE_URL%%://*}://${BASH_REMATCH[1]}"
unset _mh
# moj_contest_target <cid> — o endereço da prova em MOJ_CT_URL e os cabeçalhos do curl em MOJ_CT_HDR. Treino, id que não
# vira subdomínio, ou site fora do moj.* (IP, localhost) → o site principal. Com MOJ_HOST (teste local:
# MOJ_URL=http://127.0.0.1…), a URL fica e o Host vira <cid>.<MOJ_HOST>.
moj_contest_target(){
  local c="$1" h; MOJ_CT_URL="$MOJ_BASE_URL"; MOJ_CT_HDR=()
  if [[ "$c" != treino && "$c" =~ ^[a-z0-9][a-z0-9_-]{0,62}$ ]]; then
    if [[ -n "${MOJ_HOST:-}" ]]; then _moj_is_base "$MOJ_HOST" && MOJ_CT_HDR=(-H "Host: $c.$MOJ_HOST")
    else h="$(_moj_url_host "$MOJ_BASE_URL")"; _moj_is_base "$h" && MOJ_CT_URL="${MOJ_BASE_URL%%://*}://$c.$h"; fi
  fi
  [[ ${#MOJ_CT_HDR[@]} -eq 0 && -n "${MOJ_HOST:-}" ]] && MOJ_CT_HDR=(-H "Host: $MOJ_HOST")
  MOJ_CT_HDR+=(-A "$MOJ_UA")
  return 0
}
# moj_use_contest <cid> — daqui em diante, fala com o endereço da prova (MOJ_URL e HDR)
moj_use_contest(){ moj_contest_target "$1"; MOJ_URL="$MOJ_CT_URL"; HDR=("${MOJ_CT_HDR[@]}"); }
have jq || die "preciso do 'jq'."; have curl || die "preciso do 'curl'."

# ---- helpers PORTÁVEIS (Linux/GNU e macOS/BSD) --------------------------------------------
# base64 de um arquivo, SEM quebra de linha (GNU: -w0; BSD não tem -w e não quebra por default)
_b64enc(){ base64 -w0 < "$1" 2>/dev/null || base64 < "$1" | tr -d '\n'; }
# _b64tmp <arquivo> -> ecoa o caminho de um TEMP com o base64 do arquivo, p/ entrar no jq por
# `--rawfile`. ⚠ NUNCA passe base64 por `--arg`: o Linux limita um argumento a 128 KiB e um PDF
# de caderno (500 KB -> 665 KB em base64) mata o jq com "Argument list too long" — o mesmo
# tropeço que o /submit e o /contest/admin/users já levaram no servidor. Quem chama apaga.
_b64tmp(){ local t; t="$(mktemp)" || return 1; _b64enc "$1" > "$t" || { rm -f "$t"; return 1; }; printf '%s' "$t"; }
# decode de base64 do stdin (GNU: -d; macOS/BSD: -D)
_b64dec(){ if base64 -d </dev/null >/dev/null 2>&1; then base64 -d; else base64 -D; fi; }
# epoch de uma data legível. GNU: `date -d` aceita quase tudo. BSD/macOS NÃO tem `-d` — tem
# `-j -f <formato>`, que EXIGE o formato exato, então tentamos os que a CLI documenta.
# ⚠ O ramo GNU vem PRIMEIRO: no Linux o resultado é o de sempre, byte a byte.
# ⚠ No BSD, formato só-data ("YYYY-MM-DD") herda a HORA ATUAL (o GNU usa 00:00) — por isso a
# forma documentada leva HH:MM, e é a que casa igual nos dois.
_date2epoch(){
  local v="$1" e f
  e="$(date -d "$v" +%s 2>/dev/null)" && [[ -n "$e" ]] && { printf '%s' "$e"; return 0; }
  for f in '%Y-%m-%d %H:%M:%S' '%Y-%m-%d %H:%M' '%Y-%m-%d'; do
    e="$(date -j -f "$f" "$v" +%s 2>/dev/null)" && [[ -n "$e" ]] && { printf '%s' "$e"; return 0; }
  done
  return 1
}
# mtime em epoch (GNU stat -c %Y; BSD stat -f %m)
_mtime(){ stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }
# _hashfiles: caminhos separados por NUL no stdin -> "hash<TAB>caminho" (1 por linha). md5sum (GNU), `md5
# -r` (BSD/macOS) ou shasum. UM processo por lote (xargs -0), nunca um por arquivo: o manifesto de um pacote
# com 2.000 testes sai em fração de segundo. Entrada VAZIA = saída vazia (quem chama não manda nada).
_hashfiles(){
  if command -v md5sum >/dev/null 2>&1; then xargs -0 md5sum -- 2>/dev/null
  elif command -v md5 >/dev/null 2>&1; then xargs -0 md5 -r 2>/dev/null
  else xargs -0 shasum 2>/dev/null; fi | awk '{ h = $1; sub(/^[^ ]+ +\*?/, ""); print h "\t" $0 }'
}
# hash curto de uma string (md5sum GNU; md5 -q BSD; shasum último recurso)
_hash(){ { md5sum 2>/dev/null || md5 -q 2>/dev/null || shasum 2>/dev/null; } <<<"$1" | cut -d' ' -f1 | cut -c1-24; }
# caminho absoluto resolvendo symlinks (GNU readlink -f; fallback cd/pwd -P + readlink em loop)
_abspath(){
  if readlink -f "$1" >/dev/null 2>&1; then readlink -f "$1"; return; fi
  local t="$1" d b i=0
  while [[ -L "$t" && $i -lt 40 ]]; do d="$(cd "$(dirname "$t")" && pwd -P)"; t="$(readlink "$t")"
    [[ "$t" == /* ]] || t="$d/$t"; i=$((i+1)); done
  printf '%s/%s' "$(cd "$(dirname "$t")" && pwd -P)" "$(basename "$t")"
}
# epoch -> data legível (GNU date -d @N; BSD date -r N); falha = ecoa o epoch
_fmt_epoch(){ date -d "@$1" "${2:-+%d/%m %H:%M}" 2>/dev/null || date -r "$1" "${2:-+%d/%m %H:%M}" 2>/dev/null || echo "$1"; }

# ---- saída crua (--json): flag global tratada pelo chamador; out() imprime JSON cru quando
# RAW=1, senão aplica o filtro jq -r legível. (Antes só o moj-contest tinha.)
RAW="${RAW:-0}"
out(){ if [[ "$RAW" == 1 ]]; then cat; else jq -r "$1"; fi; }

# ---- mojtools local (comandos de autoria que rodam NA MÁQUINA: checker/interactive/fn/test --run)
# Ordem: $MOJTOOLS_DIR -> irmão do checkout da CLI -> ~/moj/mojtools. die com dica de clone.
mojtools_dir(){
  local c
  [[ -n "${MOJTOOLS_DIR:-}" && ! -f "${MOJTOOLS_DIR}/build-and-test.sh" ]] \
    && echo "$MOJ_TOOL: ⚠ MOJTOOLS_DIR aponta p/ caminho inválido ($MOJTOOLS_DIR) — tentando os fallbacks" >&2
  for c in "${MOJTOOLS_DIR:-}" "$(dirname "$(_abspath "${BASH_SOURCE[1]:-$0}")")/../mojtools" "$HOME/moj/mojtools"; do
    [[ -n "$c" && -f "$c/build-and-test.sh" ]] && { _abspath "$c"; return 0; }
  done
  die "mojtools não encontrado — só é preciso p/ checker/interactive/fn/test --run: git clone https://github.com/cd-moj/mojtools ~/moj/mojtools (ou exporte MOJTOOLS_DIR). Diagnóstico: $MOJ_TOOL doctor"
}

# ---- versão / auto-atualização (comuns a TODAS as camadas: moj, moj-contest, moj-judges,
# moj-comp). O carimbo MOJ_CLI_BUILD (topo) casa com o /moj.build servido; cmd_update baixa
# os artefatos servidos e troca no lugar (usa $0 — vale no repo E no artefato inlined).
_server_build(){ curl -fsS --max-time 3 "${HDR[@]}" "$MOJ_URL/moj.build" 2>/dev/null | head -1 || true; }
cmd_version(){ local srv
  echo "$MOJ_TOOL build: $MOJ_CLI_BUILD"
  srv="$(_server_build)"
  if [[ -n "$srv" ]]; then
    echo "servidor ($MOJ_URL): build $srv"
    [[ "$MOJ_CLI_BUILD" == dev || "$MOJ_CLI_BUILD" == "$srv" ]] || echo "  ⚠ DESATUALIZADO — rode: $MOJ_TOOL update"
  else
    echo "servidor ($MOJ_URL): build indisponível"
  fi }
cmd_update(){ local self dir t dst tmp new nup=0 old="$MOJ_CLI_BUILD"
  self="$(readlink -f "$(_abspath "$0")" 2>/dev/null || _abspath "$0")"
  dir="$(dirname "$self")"
  for t in moj moj-contest moj-judges moj-comp; do
    dst="$dir/$t"
    [[ "$t" == "${self##*/}" || -f "$dst" ]] || continue     # o próprio + as camadas presentes
    tmp="$(mktemp "$dst.new.XXXXXX" 2>/dev/null)" || die "sem permissão de escrita em $dir — rode: sudo $MOJ_TOOL update"
    curl -fsS --max-time 60 "${HDR[@]}" -o "$tmp" "$MOJ_URL/$t" || { rm -f "$tmp"; die "download falhou: $MOJ_URL/$t"; }
    bash -n "$tmp" 2>/dev/null || { rm -f "$tmp"; die "artefato baixado inválido ($t) — nada foi trocado"; }
    chmod +x "$tmp"; mv -f "$tmp" "$dst"
    nup=$((nup+1))
  done
  new="$(grep -m1 '^MOJ_CLI_BUILD=' "$dir/${self##*/}" 2>/dev/null | cut -d'"' -f2)"
  echo "atualizado: $nup artefato(s) em $dir (build $old -> ${new:-?})"; }

# token_file [contest] -> caminho do token daquela sessão (não cria nada)
# (local a=x b=$a NÃO funciona com set -u: o `local` expande os argumentos antes de atribuir)
token_file(){ local c f; c="${1:-$CONTEST}"; f="$CFG/token-$c"
  [[ -f "$f" ]] && { printf '%s' "$f"; return; }
  [[ "$c" == treino && -f "$CFG/token" ]] && { printf '%s' "$CFG/token"; return; }
  printf '%s' "$f"; }
# token_save [contest]  (token no stdin) — grava com umask 077 (+ o header-file do curl)
token_save(){ local c="${1:-$CONTEST}"; mkdir -p "$CFG"; chmod 700 "$CFG" 2>/dev/null || true
  ( umask 077; cat > "$CFG/token-$c"
    printf 'Authorization: Bearer %s' "$(cat "$CFG/token-$c")" > "$CFG/hdr-$c" ); }
token_drop(){ local c="${1:-$CONTEST}"; rm -f "$CFG/token-$c" "$CFG/hdr-$c"
  [[ "$c" == treino ]] && rm -f "$CFG/token" "$CFG/hdr"; return 0; }
need_login(){ [[ -f "$(token_file)" ]] || die "faça '$MOJ_TOOL login' primeiro."; }
# session_logout [contest] — encerra a sessão NO SERVIDOR (POST /auth/logout, o que o "Sair" da web faz) e apaga a
# local. A sessão do MOJ não expira por tempo: só apagar o token deixava a sessão valendo para quem tivesse o arquivo
# (máquina de laboratório). Nunca morre: sem rede ou com o servidor fora, apaga a local mesmo assim (o de antes).
# Diz o que fez no stdout (o aviso no stderr) e sai com 0: a sessão desta máquina sempre sai.
# Fala com o MOJ_URL/HDR correntes (moj-comp: o endereço da prova, já escolhido pelo moj_use_contest).
session_logout(){ local c="${1:-$CONTEST}" hf code
  hf="$(auth_hdr_file "$c" 2>/dev/null || true)"
  [[ -n "$hf" ]] || { token_drop "$c"; echo "não havia sessão aberta em '$c'."; return 0; }
  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 "${HDR[@]}" -H "@$hf" -X POST \
            -H 'Content-Type: application/json' --data-binary '{}' \
            "$MOJ_URL/api/v1/auth/logout?contest=$(enc "$c")" 2>/dev/null)" || true
  code="${code:-000}"
  token_drop "$c"
  if [[ "$code" =~ ^2 ]]; then echo "deslogado de '$c' (sessão encerrada no servidor)."; return 0; fi
  printf '%s: ⚠ não consegui encerrar a sessão no servidor (HTTP %s): ela pode continuar valendo lá.\n' "$MOJ_TOOL" "$code" >&2
  echo "deslogado de '$c' só nesta máquina."
  return 0; }
# auth_hdr_file [contest] -> header-file p/ `curl -H @arquivo`: o token NUNCA vai no argv
# (o -H "…Bearer …" aparece no ps/cmdline p/ qualquer usuário — ruim em máquina de lab).
# Migração preguiçosa: sessão antiga (só token-<c>) ganha o hdr na 1ª chamada.
auth_hdr_file(){ local c tf h; c="${1:-$CONTEST}"; tf="$(token_file "$c")"; h="$CFG/hdr-$c"
  [[ -f "$tf" ]] || return 1
  if [[ ! -f "$h" || "$h" -ot "$tf" ]]; then
    ( umask 077; printf 'Authorization: Bearer %s' "$(cat "$tf")" > "$h" ) 2>/dev/null || return 1
  fi
  printf '%s' "$h"; }

# _api_fail <http-code> <corpo> — mensagem de erro ÚTIL. Quando o corpo NÃO é JSON (a página de erro
# do NGINX: 504/502/413), o `jq` saía vazio e o usuário via só "moj:  (504)" — sem pista nenhuma, e
# sem saber que num timeout o servidor pode ter aplicado o pedido PELA METADE.
# Com API_SOFT=1 não mata: só devolve !=0 (o chamador trata o código; ver o 409 do push).
_api_fail(){
  local code="$1" out="$2" msg
  msg="$(jq -r '.error.message // .message // empty' <<<"$out" 2>/dev/null || true)"
  # 409 com `blockers` (promoção de rodada): mostra cada bloqueador — sem isso a CLI só dizia
  # "não está pronta" e o admin não sabia o quê resolver
  local _bl; _bl="$(jq -r '.blockers[]? | "  ⛔ \(.code): \(.detail)"' <<<"$out" 2>/dev/null || true)"
  [[ -n "$_bl" ]] && msg="$msg
$_bl"
  # gate de navegador por sede: a CLI só entra na MÁQUINA DE PROVA (lê /etc/moj/user-agent)
  # time fora do endereço do contest (o servidor diz qual é): a CLI nova já fala com ele — a antiga, não
  if [[ "$(jq -r '.error.code // empty' <<<"$out" 2>/dev/null || true)" == host_required ]]; then
    msg="$msg
  o time entra pelo endereço do contest: $(jq -r '.error.url // empty' <<<"$out" 2>/dev/null || true)
  rode '$MOJ_TOOL update' e '$MOJ_TOOL login <cid>' de novo."
  fi
  if [[ "$(jq -r '.error.code // empty' <<<"$out" 2>/dev/null || true)" == author_treino_only ]]; then
    msg="$msg
  autoria de problema só com a sessão do TREINO: rode '$MOJ_TOOL update' e '$MOJ_TOOL login' (sem MOJ_CONTEST)."
  fi
  if [[ "$(jq -r '.error.code // empty' <<<"$out" 2>/dev/null || true)" == ua_gate ]]; then
    msg="$msg
  este contest só aceita o navegador da imagem da sede. Rode a CLI NA MÁQUINA DE PROVA (ela lê o
  User-Agent da imagem em ${MOJ_UA_FILE:-/etc/moj/user-agent}; UA em uso: $MOJ_UA) ou peça isenção à organização."
  fi
  if [[ -z "$msg" ]]; then
    case "$code" in
      504|502) msg="o servidor passou do tempo-limite — o pedido PODE ter sido aplicado pela metade; confira com '$MOJ_TOOL info <id>' antes de repetir";;
      413)     msg="pacote grande demais p/ o servidor (client_max_body_size)";;
      000|'')  msg="não consegui falar com $MOJ_URL (rede? URL?)";;
      *)       msg="erro do servidor (resposta não-JSON)";;
    esac
  fi
  [[ "${API_SOFT:-0}" == 1 ]] && return 1
  die "$msg${code:+ ($code)}"
}
# AVISO DE CLI DESATUALIZADA: o servidor manda X-Moj-Cli-Status (current|outdated|dev|legacy) e
# X-Moj-Cli-Latest em toda resposta a uma CLI (cdmoj lib/cli-version.sh; referência = /moj.build).
# "outdated" vira UM aviso por dia no stderr (stamp em $CFG) e nunca interrompe o comando. As
# funções de rede gravam os cabeçalhos com `-D` ao lado do corpo e passam por aqui.
_cli_hdr_check(){ local f="${1:-}" st="" lt="" k v stamp
  [[ -s "$f" ]] || return 0
  while IFS=: read -r k v; do
    case "${k,,}" in x-moj-cli-status) st="${v//[[:space:]]/}";; x-moj-cli-latest) lt="${v//[[:space:]]/}";; esac
  done < "$f"
  [[ "$st" == outdated ]] || return 0
  stamp="$CFG/.update-warned"
  [[ -f "$stamp" ]] && (( $(date +%s) - $(_mtime "$stamp") < 86400 )) && return 0
  ( umask 077; mkdir -p "$CFG" && : > "$stamp" ) 2>/dev/null
  printf '%s: ⚠ há uma versão nova da CLI (sua build %s; servidor %s) — rode: %s update\n' "$MOJ_TOOL" "$MOJ_CLI_BUILD" "${lt:-?}" "$MOJ_TOOL" >&2
  return 0
}
# 429 do NGINX no `/problems/*` (o balde da autoria: teto por sessão, por IP e global, 10/11/2026): o pedido nem chegou à API,
# então repetir é seguro, inclusive POST. Espera 1, 2, 4, 8 s (+ até 1 s de dispersão) e desiste na 5ª. O 429 da API
# (corpo JSON: `submit_busy`, `busy` do jplag…) NÃO repete — é resposta de regra, e o chamador mostra a mensagem.
# Uso: _api_retry_429 <código> <arquivo-do-corpo> <tentativa> → rc 0 = tentar de novo (já esperou).
_api_retry_429(){ local code="$1" f="$2" n="$3" p="${4:-}"
  [[ "$code" == 429 ]] || return 1
  # SÓ a autoria (o balde do /problems/*): no resto o 429 do nginx é o quebra-circuito do contest ou o anteparo do
  # treino, e repetir somaria carga a quem já está afogado (revisão de 10/11/2026; o core.sh também serve moj-comp e
  # moj-contest)
  [[ "$p" == /problems/* ]] || return 1
  (( n < ${MOJ_RETRY_429:-4} )) || return 1
  jq -e . "$f" >/dev/null 2>&1 && return 1
  sleep "$(( 1 << n )).$(( RANDOM % 10 ))"
  return 0; }
api(){ # api METHOD PATH [json] -> corpo JSON (erro -> die). Token resolvido POR CHAMADA.
  local m="$1" p="$2" data="${3:-}" auth=() out code tmp hf; tmp="$(mktemp)"
  hf="$(auth_hdr_file 2>/dev/null || true)"; [[ -n "$hf" ]] && auth=(-H "@$hf")
  local n=0
  while :; do
    if [[ -n "$data" ]]; then code="$(printf '%s' "$data" | curl -sS -o "$tmp" -D "$tmp.h" -w '%{http_code}' "${HDR[@]}" "${auth[@]}" -X "$m" -H 'Content-Type: application/json' --data-binary @- "$MOJ_URL/api/v1$p" 2>/dev/null || true)"
    else code="$(curl -sS -o "$tmp" -D "$tmp.h" -w '%{http_code}' "${HDR[@]}" "${auth[@]}" -X "$m" "$MOJ_URL/api/v1$p" 2>/dev/null || true)"; fi
    _api_retry_429 "$code" "$tmp" "$n" "$p" || break; n=$(( n + 1 ))
  done
  out="$(cat "$tmp")"; _cli_hdr_check "$tmp.h"; rm -f "$tmp" "$tmp.h"
  [[ "$code" =~ ^2 ]] && { printf '%s' "$out"; return 0; }
  _api_fail "$code" "$out"
}
# cache local de GET: devolve o que está salvo se ainda fresco (TTL s); senão busca e grava.
# Evita repetir round-trips caros. MOJ_NO_CACHE=1 ignora o cache.
api_get_cached(){ local ttl="$1" p="$2" cf age out
  [[ "${MOJ_NO_CACHE:-0}" == 1 ]] && { api GET "$p"; return; }
  cf="$CFG/cache/$(_hash "$p").json"
  age=$(( $(date +%s) - $(_mtime "$cf") ))
  if [[ -f "$cf" ]] && (( age < ttl )); then cat "$cf"; return 0; fi
  out="$(api GET "$p")" || return 1
  ( umask 077; mkdir -p "$(dirname "$cf")" 2>/dev/null; printf '%s' "$out" > "$cf" ) 2>/dev/null
  printf '%s' "$out"; }
# sem rede o curl JÁ imprime "000" pelo -w e sai com erro: o `|| echo 000` de antes emendava outro e devolvia
# "000000" (a mensagem do push dizia "HTTP 000000") — o código sai uma vez só, e vazio vira 000
http_code(){ local m="$1" p="$2" auth=() hf c
  hf="$(auth_hdr_file 2>/dev/null || true)"; [[ -n "$hf" ]] && auth=(-H "@$hf")
  c="$(curl -sS -o /dev/null -w '%{http_code}' "${HDR[@]}" "${auth[@]}" -X "$m" "$MOJ_URL/api/v1$p" 2>/dev/null)" || true
  printf '%s' "${c:-000}"; }
api_post_file(){ # api_post_file PATH BODYFILE -> POST grande (corpo via arquivo; evita ARG_MAX)
  # NUNCA chame dentro de um pipe (`api_post_file … | jq`): o `die` mata só o subshell, o `jq` da
  # ponta sai 0 e o push FALHAVA COM rc=0 — script nenhum detectava. Use `resp="$(api_post_file …)"`.
  local p="$1" f="$2" auth=() out code tmp hf; tmp="$(mktemp)"
  hf="$(auth_hdr_file 2>/dev/null || true)"; [[ -n "$hf" ]] && auth=(-H "@$hf")
  local n=0
  while :; do
    code="$(curl -sS -o "$tmp" -D "$tmp.h" -w '%{http_code}' "${HDR[@]}" "${auth[@]}" -X POST -H 'Content-Type: application/json' --data-binary @"$f" "$MOJ_URL/api/v1$p" 2>/dev/null || true)"
    _api_retry_429 "$code" "$tmp" "$n" "$p" || break; n=$(( n + 1 ))
  done
  out="$(cat "$tmp")"; _cli_hdr_check "$tmp.h"; rm -f "$tmp" "$tmp.h"
  API_LAST_CODE="$code"
  API_LAST_BODY="$out"   # com API_SOFT=1 o _api_fail não imprime: o chamador lê a msg daqui
  [[ "$code" =~ ^2 ]] && { printf '%s' "$out"; return 0; }
  _api_fail "$code" "$out"
}
# download autenticado p/ arquivo: api_get_to_file PATH DESTFILE (falha -> die)
api_get_to_file(){ local p="$1" dest="$2" auth=() code hf hdr
  hf="$(auth_hdr_file 2>/dev/null || true)"; [[ -n "$hf" ]] && auth=(-H "@$hf")
  hdr="$(mktemp)"
  local n=0
  while :; do
    code="$(curl -sS -o "$dest" -D "$hdr" -w '%{http_code}' "${HDR[@]}" "${auth[@]}" "$MOJ_URL/api/v1$p" 2>/dev/null || true)"
    _api_retry_429 "$code" "$dest" "$n" "$p" || break; n=$(( n + 1 ))
  done
  _cli_hdr_check "$hdr"; rm -f "$hdr"
  [[ "$code" =~ ^2 ]] || { [[ -f "$dest" ]] && rm -f "$dest"; die "download falhou${code:+ ($code)}"; }
}
enc(){ jq -rn --arg s "$1" '$s|@uri'; }
slurp(){ [[ -f "$1" ]] && jq -Rs . < "$1" || printf '""'; }
pause(){ read -rsp "  (enter p/ continuar) " _ </dev/tty; echo; }
ask(){ local p="$1" def="${2:-}" v; read -e -i "$def" -r -p "$p" v </dev/tty || true; printf '%s' "$v"; }

# JQ_JOB_WIDTH — `def jobwidth:` a LARGURA de um job em execução (current_jobs do /treino/admin/judges) em
# palavras: testes ao mesmo tempo × slots por teste = slots ocupados. "[4 slots, 4 cpu/teste]" parecia 4
# testes em paralelo; era 1 teste com as 4 CPUs juntas (CPUNEEDED=4 — relato de 30/09/2026). Vazio p/ job
# de 1 slot. cpu_needed < test_cpus = CPUs a mais pela memória (MEMLIMITMB — o escalonador as reserva).
# É o que o servidor CONCEDEU: par_max = testes por vez, test_cpus = CPUs de cada teste.
JQ_JOB_WIDTH='def jobwidth:
  ((.slots // 1) | tonumber? // 1) as $s | ((.par_max // 1) | tonumber? // 1) as $p
  | ((.test_cpus // 1) | tonumber? // 1) as $c | ((.cpu_needed // 0) | tonumber? // 0) as $cn
  | (if $p > 0 then (($s / $p) | round) else $s end) as $k
  | (if .same_numa == true then ", mesmo nó NUMA" else "" end) as $nm
  | if $s <= 1 and $c <= 1 then ""
    else " [\($s) slots = "
      + (if $p > 1 then "\($p) testes em paralelo × \($k) slots por teste (\($c) CPUs cada\($nm))"
         else "1 teste por vez × \($k) slots (\($c) CPUs juntas\($nm))" end)
      + (if $cn > 0 and $c > $cn then " — CPUNEEDED=\($cn); +\($c - $cn) CPU(s) pela memória" else "" end)
      + "]" end;'

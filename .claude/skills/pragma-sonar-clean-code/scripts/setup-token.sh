#!/usr/bin/env bash
# Guarda TU token personal de SonarQube de forma segura y lo valida contra el servidor.
#
# Uso:
#   setup-token.sh [--store auto|keychain|file] [--dry-run] [--status] [--no-validate]
#
#   --store      Donde guardarlo. auto: llavero (macOS Keychain o secret-tool de Linux) y, si no
#                existe, un archivo ~/.config/sonarqube-bancolombia/token con permisos 600.
#   --dry-run    Muestra que haria, sin pedir el token, sin red y sin escribir nada.
#   --status     Dice de donde se resolveria el token hoy y si el servidor lo acepta (no lo imprime).
#   --no-validate  Guarda sin consultar /api/authentication/validate.
#
# Antes: define SONARQUBE_URL con la URL HTTPS de tu servidor y genera tu token en
# <SONARQUBE_URL>/account/security (ver docs/TOKEN.md).
# El token se lee sin eco (read -s), nunca se imprime y nunca se acepta por argumento.
set -euo pipefail

SQ_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SQ_SCRIPT_DIR/lib/common.sh"

usage() { sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

STORE="auto"
DRY_RUN=0
STATUS=0
VALIDATE=1

while [ $# -gt 0 ]; do
  case "$1" in
    --store) [ $# -ge 2 ] || sq_die "--store requiere auto, keychain o file"; STORE="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --status) STATUS=1; shift ;;
    --no-validate) VALIDATE=0; shift ;;
    --token | --token=*) sq_die "El token no se acepta por argumento: se pide de forma interactiva y sin eco." ;;
    -h | --help) usage; exit 0 ;;
    *) sq_die "Argumento desconocido: $1" ;;
  esac
done
case "$STORE" in auto | keychain | file) ;; *) sq_die "--store debe ser auto, keychain o file" ;; esac

sq_resolve_url
URL_TXT="${SQ_URL:-<SONARQUBE_URL>}"
OS="$(uname -s)"

keychain_available() {
  case "$OS" in
    Darwin) command -v security >/dev/null 2>&1 ;;
    Linux) command -v secret-tool >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

if [ "$STORE" = "auto" ]; then
  if keychain_available; then STORE="keychain"; else STORE="file"; fi
fi
if [ "$STORE" = "keychain" ] && ! keychain_available; then
  sq_die "No hay llavero disponible en este sistema (macOS: security; Linux: secret-tool). Usa --store file."
fi

validate_token() {
  # Valida $1 contra /api/authentication/validate sin imprimirlo. Devuelve 0 si es valido.
  local out code
  sq_need_url
  sq_need_curl
  sq_need_python
  out="$SQ_TMP/validate.json"
  sq_preflight
  SQ_TOKEN="$1"
  code="$(sq_get "$SQ_URL/api/authentication/validate" "$out")"
  SQ_TOKEN=""
  case "$code" in
    200) python3 "$SQ_SCRIPT_DIR/lib/sonar_json.py" valid "$out" ;;
    000) sq_err "Sin respuesta del servidor: conecta la VPN o la red corporativa y revisa SONARQUBE_URL."; return 2 ;;
    401) sq_err "El servidor rechazo el token (HTTP 401): copiaste mal el valor o expiro."; return 1 ;;
    *) sq_err "HTTP $code al validar el token."; return 1 ;;
  esac
}

describe_plan() {
  sq_msg "Servidor:  $URL_TXT"
  case "$STORE" in
    keychain)
      if [ "$OS" = "Darwin" ]; then
        sq_msg "Destino:   Llavero de macOS, servicio '$SQ_KEYCHAIN_SERVICE'"
        sq_msg "Comando:   security -i (add-generic-password -a \$USER -s $SQ_KEYCHAIN_SERVICE -w <token por stdin> -U)"
      else
        sq_msg "Destino:   secret-tool, servicio '$SQ_KEYCHAIN_SERVICE'"
        sq_msg "Comando:   secret-tool store --label=... service $SQ_KEYCHAIN_SERVICE (token por stdin)"
      fi ;;
    file)
      sq_msg "Destino:   archivo $SQ_TOKEN_FILE (carpeta 700, archivo 600)" ;;
  esac
  sq_msg "Validacion: GET $URL_TXT/api/authentication/validate con Authorization: Bearer (token por stdin de curl)"
}

if [ "$STATUS" -eq 1 ]; then
  sq_make_tmp
  if sq_resolve_token; then
    sq_msg "Token encontrado en: $SQ_TOKEN_SOURCE"
    if [ "$DRY_RUN" -eq 1 ]; then
      sq_msg "(--dry-run: no se consulta al servidor)"
      exit 0
    fi
    rc=0
    validate_token "$SQ_TOKEN" || rc=$?
    if [ "$rc" -eq 0 ]; then sq_msg "El servidor acepta el token."; exit 0; fi
    exit 1
  fi
  sq_msg "No hay token configurado. Ejecuta setup-token.sh (guia: docs/TOKEN.md)."
  exit 3
fi

if [ "$DRY_RUN" -eq 1 ]; then
  sq_msg "== setup-token.sh --dry-run: no se pide el token, no hay red y no se escribe nada =="
  sq_msg "Paso 1: genera un User Token en $URL_TXT/account/security (nombre sugerido kiro-skill-<tu-usuario>, expiracion 30-90 dias)."
  sq_msg "Paso 2: ejecuta este script sin --dry-run y pega el token cuando lo pida (no se vera en pantalla)."
  describe_plan
  if keychain_available; then sq_msg "Llavero detectado: si"; else sq_msg "Llavero detectado: no (se usaria archivo 600)"; fi
  sq_msg "Orden de lectura posterior: SONARQUBE_TOKEN, llavero, archivo 600 (permisos mas abiertos se rechazan)."
  exit 0
fi

[ -t 0 ] || sq_die "Este script es interactivo: ejecutalo en una terminal (el token no se lee de pipes ni de argumentos)."
sq_make_tmp
[ "$VALIDATE" -eq 0 ] || sq_need_url

sq_msg "1) Abre $URL_TXT/account/security"
sq_msg "2) En 'Generate Tokens' crea un User Token propio (nombre sugerido: kiro-skill-<tu-usuario>, expiracion 30-90 dias)."
sq_msg "3) Copialo (solo se muestra una vez) y pegalo aqui. No se vera en pantalla."
sq_msg ""
describe_plan
sq_msg ""

TOKEN_IN=""
printf 'Token de Sonar: ' >&2
IFS= read -r -s TOKEN_IN </dev/tty || true
printf '\n' >&2
TOKEN_IN="$(sq_trim "$TOKEN_IN")"
if [ -z "$TOKEN_IN" ]; then
  sq_die "No se recibio ningun token."
fi
if ! sq_token_ok "$TOKEN_IN"; then
  TOKEN_IN=""
  sq_die "El valor pegado tiene caracteres no validos para un token. No se guardo nada."
fi

if [ "$VALIDATE" -eq 1 ]; then
  rc=0
  validate_token "$TOKEN_IN" || rc=$?
  if [ "$rc" -ne 0 ]; then
    TOKEN_IN=""
    sq_die "Validacion fallida: no se guardo nada. Revisa el token y la VPN, o usa --no-validate."
  fi
  sq_msg "El servidor acepta el token."
fi

store_keychain() {
  local user="${USER:-$(id -un)}" kc=""
  if [ "$OS" = "Darwin" ]; then
    [ -z "${SONARQUBE_KEYCHAIN:-}" ] || kc=" \"$SONARQUBE_KEYCHAIN\""
    # security -i lee el comando por stdin: el token no pasa por argv ni queda en el historial.
    printf 'add-generic-password -a "%s" -s "%s" -w "%s" -U%s\n' "$user" "$SQ_KEYCHAIN_SERVICE" "$TOKEN_IN" "$kc" |
      security -i >/dev/null 2>&1 || return 1
  else
    printf '%s' "$TOKEN_IN" |
      secret-tool store --label="SonarQube Bancolombia (pragma-sonar-clean-code)" service "$SQ_KEYCHAIN_SERVICE" || return 1
  fi
}

store_file() {
  local dir answer=""
  dir="$(dirname "$SQ_TOKEN_FILE")"
  if [ -e "$SQ_TOKEN_FILE" ]; then
    printf 'Ya existe %s. Reemplazar? [s/N] ' "$SQ_TOKEN_FILE" >&2
    read -r answer </dev/tty || true
    case "$answer" in s | S | si | SI | y | Y) ;; *) sq_die "No se reemplazo el archivo existente." ;; esac
  fi
  mkdir -p "$dir"
  chmod 700 "$dir"
  (umask 077 && printf '%s\n' "$TOKEN_IN" >"$SQ_TOKEN_FILE")
  chmod 600 "$SQ_TOKEN_FILE"
}

case "$STORE" in
  keychain)
    store_keychain || { TOKEN_IN=""; sq_die "No se pudo guardar en el llavero. Prueba --store file."; }
    sq_msg "Token guardado en el llavero (servicio '$SQ_KEYCHAIN_SERVICE')." ;;
  file)
    store_file
    sq_msg "Token guardado en $SQ_TOKEN_FILE con permisos 600." ;;
esac
TOKEN_IN=""

sq_msg ""
sq_msg "Listo. Verifica con: scripts/setup-token.sh --status"
sq_msg "Recuerda renovarlo antes de que expire y revocarlo en $URL_TXT/account/security si sospechas que se filtro."

# shellcheck shell=bash
# shellcheck disable=SC2034  # las variables SQ_* las usan los scripts que cargan este archivo
# Funciones comunes de los scripts. Se carga con: source "$SQ_SCRIPT_DIR/lib/common.sh"
# Portable a bash 3.2 (macOS): sin arrays asociativos, sin mapfile.
#
# SEGURIDAD DEL TOKEN
# - El token se lee de: (1) SONARQUBE_TOKEN, (2) llavero del sistema, (3) archivo 600.
# - Nunca se acepta por argumento de linea de comandos ni se imprime.
# - Se envia a curl por stdin (-K -), asi no aparece en la lista de procesos.

# Los scripts de Python no escriben bytecode: la carpeta instalada queda limpia y run-tests.sh es repetible.
export PYTHONDONTWRITEBYTECODE=1
SQ_KEYCHAIN_SERVICE="${SONARQUBE_KEYCHAIN_SERVICE:-sonarqube-bancolombia}"
SQ_TOKEN_FILE="${SONARQUBE_TOKEN_FILE:-$HOME/.config/sonarqube-bancolombia/token}"
SQ_TOKEN=""
SQ_TOKEN_SOURCE="ninguna"
SQ_URL=""
SQ_TMP=""

sq_msg()  { printf '%s\n' "$*"; }
sq_warn() { printf 'AVISO: %s\n' "$*" >&2; }
sq_err()  { printf 'ERROR: %s\n' "$*" >&2; }
sq_die()  { sq_err "$*"; exit 2; }

sq_need_python() {
  command -v python3 >/dev/null 2>&1 || sq_die "Se requiere python3 (libreria estandar)."
}

sq_need_curl() {
  command -v curl >/dev/null 2>&1 || sq_die "Se requiere curl."
}

sq_make_tmp() {
  SQ_TMP="$(mktemp -d "${TMPDIR:-/tmp}/pragma-sonar.XXXXXX")" || sq_die "No se pudo crear un directorio temporal."
  trap 'sq_cleanup' EXIT
}

sq_cleanup() {
  if [ -n "$SQ_TMP" ] && [ -d "$SQ_TMP" ]; then
    rm -rf "$SQ_TMP"
  fi
  return 0
}

# Convierte un texto a percent-encoding (ramas como feature/x, claves con espacios, etc.).
sq_urlencode() {
  local LC_ALL=C
  local s="$1" out="" c i
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      [a-zA-Z0-9.~_-]) out="$out$c" ;;
      *) out="$out$(printf '%%%02X' "'$c")" ;;
    esac
  done
  printf '%s' "$out"
}

# URL del servidor: solo SONARQUBE_URL. No hay valor por defecto porque el host de SonarQube es
# interno de cada organizacion y no se publica. Si esta definida, debe ser https.
sq_resolve_url() {
  SQ_URL="${SONARQUBE_URL:-}"
  SQ_URL="${SQ_URL%/}"
  case "$SQ_URL" in
    "" | https://*) ;;
    *) sq_die "SONARQUBE_URL debe empezar con https:// (valor actual no valido)." ;;
  esac
}

# Exige la URL antes de cualquier consulta de red.
sq_need_url() {
  [ -n "$SQ_URL" ] || sq_die "Falta SONARQUBE_URL. Define la URL HTTPS de tu servidor SonarQube, la misma de sonar.host.url en tu pipeline. Ejemplo: export SONARQUBE_URL=https://sonar.example.com"
}

# Codigos de salida dedicados a la conectividad (los usan todos los scripts que consultan Sonar):
#   4 = servidor inalcanzable (timeout, DNS, conexion rechazada): normalmente falta la VPN o la red corporativa.
#   5 = fallo TLS del certificado: usa SONARQUBE_CA_BUNDLE (nunca desactives la verificacion).
SQ_EXIT_SIN_RED=4
SQ_EXIT_TLS=5
# Comprobacion previa de alcance (timeout corto, SONARQUBE_PREFLIGHT_TIMEOUT, 10 s por defecto) contra
# $SQ_URL/api/system/status. Termina el script con 4 (sin red), 5 (TLS) o 2 (HTTP 401/403/otro);
# con HTTP 200 no hace nada y el script continua. No imprime el token ni la salida del servidor.
sq_preflight() {
  local rc=0 code="" url="$SQ_URL" t="${SONARQUBE_PREFLIGHT_TIMEOUT:-10}"
  local -a args
  args=(-sS --proto '=https' --tlsv1.2 --max-time "$t" -o /dev/null -w '%{http_code}')
  if [ -n "${SONARQUBE_CA_BUNDLE:-}" ]; then
    [ -f "$SONARQUBE_CA_BUNDLE" ] || sq_die "SONARQUBE_CA_BUNDLE no apunta a un archivo existente."
    args+=(--cacert "$SONARQUBE_CA_BUNDLE")
  fi
  code="$(curl "${args[@]}" "$url/api/system/status" 2>/dev/null)" || rc=$?
  if [ "$rc" -ne 0 ]; then
    case "$rc" in
      35 | 51 | 58 | 59 | 60 | 66 | 77 | 82 | 83 | 90 | 91)
        sq_err "Fallo TLS al conectar con $url (curl $rc): el certificado no es de confianza para este equipo."
        sq_err "Si tu organizacion usa una CA corporativa, apunta SONARQUBE_CA_BUNDLE a su archivo PEM. No desactives la verificacion TLS."
        exit "$SQ_EXIT_TLS" ;;
      *)
        sq_err "No se pudo alcanzar SonarQube en $url (curl $rc). Este servidor suele requerir VPN o red corporativa: conecta la VPN y vuelve a intentarlo."
        sq_err "Mientras tanto, usa el verificador estatico offline (scripts/verificar_umbrales.py)."
        exit "$SQ_EXIT_SIN_RED" ;;
    esac
  fi
  case "$code" in
    200) return 0 ;;
    401 | 403) sq_err "HTTP $code en $url: el servidor exige credenciales validas. Revisa tu token (scripts/setup-token.sh, docs/TOKEN.md)."; exit 2 ;;
    *) sq_err "SonarQube respondio HTTP $code en $url/api/system/status; el servicio puede estar caido o la URL no ser la correcta."; exit 2 ;;
  esac
}

# Permisos octales del archivo (macOS y Linux difieren en stat).
sq_file_mode() {
  if [ "$(uname -s)" = "Darwin" ]; then
    stat -f '%Lp' "$1"
  else
    stat -c '%a' "$1"
  fi
}

# El token solo puede tener caracteres seguros; si no, se descarta sin imprimirlo.
sq_token_ok() {
  case "$1" in
    "" | *[!A-Za-z0-9_.-]*) return 1 ;;
    *) return 0 ;;
  esac
}

sq_trim() {
  # Quita espacios y saltos de linea de los extremos.
  local v="$1"
  v="${v#"${v%%[![:space:]]*}"}"
  v="${v%"${v##*[![:space:]]}"}"
  printf '%s' "$v"
}

# Resuelve el token en este orden: entorno, llavero, archivo con permisos 600.
# Deja SQ_TOKEN (vacio si no hay) y SQ_TOKEN_SOURCE (entorno|llavero|archivo|ninguna).
sq_resolve_token() {
  local candidate="" mode

  if [ -n "${SONARQUBE_TOKEN:-}" ]; then
    candidate="$(sq_trim "$SONARQUBE_TOKEN")"
    if sq_token_ok "$candidate"; then
      SQ_TOKEN="$candidate"; SQ_TOKEN_SOURCE="entorno (SONARQUBE_TOKEN)"; return 0
    fi
    sq_warn "SONARQUBE_TOKEN tiene un formato inesperado; se ignora."
  fi

  candidate="$(sq_read_keychain || true)"
  candidate="$(sq_trim "$candidate")"
  if sq_token_ok "$candidate"; then
    SQ_TOKEN="$candidate"; SQ_TOKEN_SOURCE="llavero"; return 0
  fi

  if [ -f "$SQ_TOKEN_FILE" ]; then
    mode="$(sq_file_mode "$SQ_TOKEN_FILE" 2>/dev/null || echo "")"
    case "$mode" in
      600 | 400)
        candidate="$(sq_trim "$(cat "$SQ_TOKEN_FILE")")"
        if sq_token_ok "$candidate"; then
          SQ_TOKEN="$candidate"; SQ_TOKEN_SOURCE="archivo ($SQ_TOKEN_FILE)"; return 0
        fi
        sq_warn "El archivo de token existe pero su contenido no tiene formato valido; se ignora."
        ;;
      *)
        sq_warn "El archivo $SQ_TOKEN_FILE tiene permisos '$mode'; se rechaza. Ejecuta: chmod 600 \"$SQ_TOKEN_FILE\""
        ;;
    esac
  fi

  SQ_TOKEN=""; SQ_TOKEN_SOURCE="ninguna"
  return 1
}

# Lee el token del llavero del sistema. Imprime solo el valor (o nada).
sq_read_keychain() {
  case "$(uname -s)" in
    Darwin)
      command -v security >/dev/null 2>&1 || return 1
      if [ -n "${SONARQUBE_KEYCHAIN:-}" ]; then
        security find-generic-password -s "$SQ_KEYCHAIN_SERVICE" -w "$SONARQUBE_KEYCHAIN" 2>/dev/null
      else
        security find-generic-password -s "$SQ_KEYCHAIN_SERVICE" -w 2>/dev/null
      fi
      ;;
    Linux)
      if command -v secret-tool >/dev/null 2>&1; then
        secret-tool lookup service "$SQ_KEYCHAIN_SERVICE" 2>/dev/null && return 0
      fi
      # WSL: variable de usuario de Windows (SONARQUBE_TOKEN definida con setx).
      if command -v powershell.exe >/dev/null 2>&1; then
        powershell.exe -NoProfile -NonInteractive -Command \
          "[Environment]::GetEnvironmentVariable('SONARQUBE_TOKEN','User')" 2>/dev/null | tr -d '\r'
        return 0
      fi
      return 1
      ;;
    MINGW* | MSYS* | CYGWIN*)
      command -v powershell.exe >/dev/null 2>&1 || return 1
      powershell.exe -NoProfile -NonInteractive -Command \
        "[Environment]::GetEnvironmentVariable('SONARQUBE_TOKEN','User')" 2>/dev/null | tr -d '\r'
      ;;
    *) return 1 ;;
  esac
}

# GET autenticado. Uso: code=$(sq_get URL ARCHIVO_SALIDA). Imprime el codigo HTTP (000 si no hubo red).
# TLS: se verifica siempre. Para una CA corporativa propia usa SONARQUBE_CA_BUNDLE (ruta a un PEM).
sq_get() {
  local url="$1" out="$2" code=""
  local -a args
  args=(-sS --proto '=https' --tlsv1.2 --max-time "${SONARQUBE_TIMEOUT:-60}" -o "$out" -w '%{http_code}')
  if [ -n "${SONARQUBE_CA_BUNDLE:-}" ]; then
    [ -f "$SONARQUBE_CA_BUNDLE" ] || sq_die "SONARQUBE_CA_BUNDLE no apunta a un archivo existente."
    args+=(--cacert "$SONARQUBE_CA_BUNDLE")
  fi
  if [ -n "$SQ_TOKEN" ]; then
    code="$(printf 'header = "Authorization: Bearer %s"\n' "$SQ_TOKEN" | curl "${args[@]}" -K - "$url")" || code="000"
  else
    code="$(curl "${args[@]}" "$url")" || code="000"
  fi
  printf '%s' "$code"
}

# Traduce un codigo HTTP a un mensaje claro. Devuelve 0 si fue 200.
sq_check_http() {
  local code="$1" out="$2" detalle=""
  case "$code" in
    200) return 0 ;;
    000) sq_err "Sin respuesta del servidor. Si perdiste la conexion, conecta la VPN o la red corporativa; revisa tambien la URL (SONARQUBE_URL) y la CA (SONARQUBE_CA_BUNDLE)." ;;
    401) sq_err "HTTP 401: el token no es valido o expiro. Genera uno nuevo y ejecuta scripts/setup-token.sh (ver docs/TOKEN.md)." ;;
    403) sq_err "HTTP 403: tu usuario no tiene permiso sobre este recurso." ;;
    404) sq_err "HTTP 404: no existe ese proyecto, rama o PR en Sonar (o aun no se ha analizado)." ;;
    *) sq_err "HTTP $code al consultar Sonar." ;;
  esac
  if [ -f "$out" ]; then
    detalle="$(python3 "$SQ_SCRIPT_DIR/lib/sonar_json.py" error "$out" 2>/dev/null || true)"
    [ -n "$detalle" ] && sq_err "Detalle de Sonar: $detalle"
  fi
  return 1
}

# Detecta clave de proyecto y rama de git. Deja SQ_PROJECT_KEY, SQ_PROJECT_KEY_SOURCE, SQ_GIT_BRANCH.
sq_detect_project() {
  local root props
  root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
  SQ_PROJECT_KEY="${SONAR_PROJECT_KEY:-}"
  SQ_PROJECT_KEY_SOURCE="variable SONAR_PROJECT_KEY"
  if [ -z "$SQ_PROJECT_KEY" ] && [ -f "$root/sonar-project.properties" ]; then
    props="$(grep -E '^[[:space:]]*sonar\.projectKey[[:space:]]*=' "$root/sonar-project.properties" | head -n 1 | cut -d= -f2- || true)"
    SQ_PROJECT_KEY="$(sq_trim "$props")"
    SQ_PROJECT_KEY_SOURCE="sonar-project.properties"
  fi
  if [ -z "$SQ_PROJECT_KEY" ]; then
    SQ_PROJECT_KEY="$(basename "$root")"
    SQ_PROJECT_KEY_SOURCE="nombre de la carpeta (confirma que coincide con la clave en Sonar)"
  fi
  SQ_GIT_BRANCH="$(git -C "$root" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
  SQ_PROJECT_ROOT="$root"
}

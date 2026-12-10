#!/usr/bin/env bash
# Consulta en vivo a SonarQube: Quality Gate, issues, security hotspots y cobertura.
#
# Uso:
#   sonar-check.sh [PROJECT_KEY] [--branch RAMA | --pr NUMERO] [--min-coverage N] [--max N]
#                  [--raiz DIR]
#
# Sin argumentos usa la clave del proyecto (SONAR_PROJECT_KEY, sonar-project.properties o el nombre
# de la carpeta de git) y la rama actual. El token NO se pasa por argumento: ver docs/TOKEN.md.
#
# Codigos de salida:
#   0  limpio: gate OK, 0 issues, 0 hotspots por revisar y cobertura >= meta
#   1  hay pendientes (issues, hotspots, gate fallido o cobertura menor a la meta)
#   2  error de uso, de red o de autenticacion
#   3  sin token: solo se corrio el verificador estatico offline y salio limpio (Sonar NO se consulto)
#   4  SonarQube inalcanzable (timeout, DNS, conexion rechazada): conecta la VPN o la red corporativa
#   5  fallo TLS del certificado: usa SONARQUBE_CA_BUNDLE (nunca desactives la verificacion)
set -euo pipefail

SQ_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SQ_SCRIPT_DIR/lib/common.sh"

usage() { sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

PROJECT_KEY_ARG=""
BRANCH=""
PR=""
MIN_COVERAGE="${SONAR_MIN_COVERAGE:-90}"
MAX_ITEMS=30
RAIZ=""

while [ $# -gt 0 ]; do
  case "$1" in
    --branch) [ $# -ge 2 ] || sq_die "--branch requiere un valor"; BRANCH="$2"; shift 2 ;;
    --pr) [ $# -ge 2 ] || sq_die "--pr requiere un numero"; PR="$2"; shift 2 ;;
    --min-coverage) [ $# -ge 2 ] || sq_die "--min-coverage requiere un valor"; MIN_COVERAGE="$2"; shift 2 ;;
    --max) [ $# -ge 2 ] || sq_die "--max requiere un valor"; MAX_ITEMS="$2"; shift 2 ;;
    --raiz) [ $# -ge 2 ] || sq_die "--raiz requiere una ruta"; RAIZ="$2"; shift 2 ;;
    --token | --token=*) sq_die "El token no se acepta por argumento. Usa SONARQUBE_TOKEN, el llavero o un archivo 600 (docs/TOKEN.md)." ;;
    -h | --help) usage; exit 0 ;;
    -*) sq_die "Opcion desconocida: $1" ;;
    *) [ -z "$PROJECT_KEY_ARG" ] || sq_die "Solo se admite una clave de proyecto."; PROJECT_KEY_ARG="$1"; shift ;;
  esac
done

[ -z "$BRANCH" ] || [ -z "$PR" ] || sq_die "Usa --branch o --pr, no ambos."
case "$PR" in "" | *[!0-9]*) [ -z "$PR" ] || sq_die "--pr debe ser un numero" ;; esac
case "$MIN_COVERAGE" in "" | *[!0-9.]*) sq_die "--min-coverage debe ser numerico" ;; esac
case "$MAX_ITEMS" in "" | *[!0-9]*) sq_die "--max debe ser un entero" ;; esac

sq_need_python
sq_make_tmp
sq_detect_project
[ -n "$RAIZ" ] || RAIZ="$SQ_PROJECT_ROOT"
PROJECT_KEY="${PROJECT_KEY_ARG:-$SQ_PROJECT_KEY}"
[ -n "$PROJECT_KEY_ARG" ] && SQ_PROJECT_KEY_SOURCE="argumento"
if [ -z "$PR" ] && [ -z "$BRANCH" ]; then
  BRANCH="$SQ_GIT_BRANCH"
  if [ "$BRANCH" = "HEAD" ]; then
    sq_warn "HEAD desacoplado: se consulta la rama principal de Sonar. Usa --branch o --pr."
    BRANCH=""
  fi
fi

sq_resolve_url
if ! sq_resolve_token; then
  sq_warn "No hay token de Sonar configurado: MODO DEGRADADO (sin consulta en vivo)."
  sq_warn "Configura el tuyo con scripts/setup-token.sh. Guia: docs/TOKEN.md"
  sq_msg "Se ejecuta solo el verificador estatico offline sobre: $RAIZ"
  rc=0
  python3 "$SQ_SCRIPT_DIR/verificar_umbrales.py" --raiz "$RAIZ" || rc=$?
  if [ "$rc" -eq 0 ]; then
    sq_warn "Sin errores estaticos, pero Sonar NO fue consultado: esto no prueba que el analisis este limpio."
    exit 3
  fi
  exit "$rc"
fi
sq_need_url
sq_need_curl
sq_preflight

KEY_ENC="$(sq_urlencode "$PROJECT_KEY")"
if [ -n "$PR" ]; then
  SCOPE_Q="pullRequest=$(sq_urlencode "$PR")"
  SCOPE_TXT="PR #$PR"
elif [ -n "$BRANCH" ]; then
  SCOPE_Q="branch=$(sq_urlencode "$BRANCH")"
  SCOPE_TXT="rama $BRANCH"
else
  SCOPE_Q=""
  SCOPE_TXT="rama principal"
fi

sq_msg "Servidor: $SQ_URL"
sq_msg "Proyecto: $PROJECT_KEY (clave tomada de: $SQ_PROJECT_KEY_SOURCE)"
sq_msg "Alcance:  $SCOPE_TXT | token: $SQ_TOKEN_SOURCE | meta de cobertura: >= ${MIN_COVERAGE}%"
sq_msg ""

PJ="$SQ_SCRIPT_DIR/lib/sonar_json.py"
PENDIENTES=0
SQ_PAGES=()

# Descarga todas las paginas de un endpoint de busqueda. Deja los archivos en SQ_PAGES.
# Uso: fetch_all NOMBRE RUTA_API "consulta-base"
fetch_all() {
  local name="$1" endpoint="$2" query="$3" page=1 total=0 out code fetched
  local page_size=500
  SQ_PAGES=()
  while :; do
    out="$SQ_TMP/$name-$page.json"
    code="$(sq_get "$SQ_URL/$endpoint?$query&ps=$page_size&p=$page" "$out")"
    sq_check_http "$code" "$out" || return 2
    read -r total _ _ < <(python3 "$PJ" paging "$out")
    SQ_PAGES+=("$out")
    fetched=$((page * page_size))
    if [ "$fetched" -ge "$total" ]; then
      break
    fi
    if [ "$fetched" -ge 10000 ]; then
      sq_warn "Sonar limita la busqueda a 10000 resultados; hay $total. Corrige y vuelve a consultar."
      break
    fi
    page=$((page + 1))
  done
  return 0
}

run_section() {
  # Ejecuta un resumen en Python y acumula pendientes. Codigo 2 = error de lectura.
  local rc=0
  "$@" || rc=$?
  case "$rc" in
    0) ;;
    1) PENDIENTES=$((PENDIENTES + 1)) ;;
    *) sq_die "No se pudo interpretar la respuesta de Sonar." ;;
  esac
}

sq_msg "== Quality Gate =="
GATE_OUT="$SQ_TMP/gate.json"
code="$(sq_get "$SQ_URL/api/qualitygates/project_status?projectKey=$KEY_ENC${SCOPE_Q:+&$SCOPE_Q}" "$GATE_OUT")"
sq_check_http "$code" "$GATE_OUT" || exit 2
run_section python3 "$PJ" gate "$GATE_OUT"

sq_msg ""
sq_msg "== Issues =="
ISSUES_Q="componentKeys=$KEY_ENC&resolved=false&types=CODE_SMELL,BUG,VULNERABILITY${SCOPE_Q:+&$SCOPE_Q}"
fetch_all issues "api/issues/search" "$ISSUES_Q" || exit 2
run_section python3 "$PJ" issues --max "$MAX_ITEMS" "${SQ_PAGES[@]}"

sq_msg ""
sq_msg "== Security hotspots =="
HOT_Q="projectKey=$KEY_ENC&status=TO_REVIEW${SCOPE_Q:+&$SCOPE_Q}"
fetch_all hotspots "api/hotspots/search" "$HOT_Q" || exit 2
run_section python3 "$PJ" hotspots --max "$MAX_ITEMS" "${SQ_PAGES[@]}"

sq_msg ""
sq_msg "== Cobertura y metricas =="
MEAS_OUT="$SQ_TMP/measures.json"
METRICS="coverage,line_coverage,branch_coverage,new_coverage,bugs,vulnerabilities,code_smells,security_hotspots,duplicated_lines_density,reliability_rating,security_rating,sqale_rating"
code="$(sq_get "$SQ_URL/api/measures/component?component=$KEY_ENC&metricKeys=$METRICS${SCOPE_Q:+&$SCOPE_Q}" "$MEAS_OUT")"
sq_check_http "$code" "$MEAS_OUT" || exit 2
SCOPE_KIND="branch"
[ -z "$PR" ] || SCOPE_KIND="pr"
run_section python3 "$PJ" measures --min "$MIN_COVERAGE" --scope "$SCOPE_KIND" "$MEAS_OUT"

sq_msg ""
if [ "$PENDIENTES" -eq 0 ]; then
  sq_msg "RESULTADO: LIMPIO (gate OK, 0 issues, 0 hotspots por revisar, cobertura en meta)."
  exit 0
fi
sq_msg "RESULTADO: CON PENDIENTES ($PENDIENTES seccion(es) con hallazgos). Corrige, vuelve a analizar en el pipeline y repite."
sq_msg "Recuerda: Sonar solo ve codigo ya analizado en esa rama o PR (docs/LIMITS.md)."
exit 1

#!/usr/bin/env bash
# Lee las condiciones VIVAS del Quality Gate de un proyecto y su estado actual.
#
# Uso:
#   quality-gate.sh [PROJECT_KEY] [--branch RAMA | --pr NUMERO] [--name NOMBRE_GATE]
#                   [--solo-condiciones]
#
# Usa: api/qualitygates/get_by_project (gate asignado), api/qualitygates/show (condiciones)
# y api/qualitygates/project_status (estado en la rama o PR). Con --name se salta la
# busqueda del gate asignado y solo muestra las condiciones de ese gate.
#
# Codigos de salida: 0 gate OK (o --solo-condiciones), 1 gate fallido, 2 error, 3 sin token,
# 4 SonarQube inalcanzable (conecta la VPN), 5 fallo TLS (SONARQUBE_CA_BUNDLE).
set -euo pipefail

SQ_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SQ_SCRIPT_DIR/lib/common.sh"

usage() { sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

PROJECT_KEY_ARG=""
BRANCH=""
PR=""
GATE_NAME=""
SOLO_CONDICIONES=0

while [ $# -gt 0 ]; do
  case "$1" in
    --branch) [ $# -ge 2 ] || sq_die "--branch requiere un valor"; BRANCH="$2"; shift 2 ;;
    --pr) [ $# -ge 2 ] || sq_die "--pr requiere un numero"; PR="$2"; shift 2 ;;
    --name) [ $# -ge 2 ] || sq_die "--name requiere un valor"; GATE_NAME="$2"; shift 2 ;;
    --solo-condiciones) SOLO_CONDICIONES=1; shift ;;
    --token | --token=*) sq_die "El token no se acepta por argumento (docs/TOKEN.md)." ;;
    -h | --help) usage; exit 0 ;;
    -*) sq_die "Opcion desconocida: $1" ;;
    *) [ -z "$PROJECT_KEY_ARG" ] || sq_die "Solo se admite una clave de proyecto."; PROJECT_KEY_ARG="$1"; shift ;;
  esac
done

[ -z "$BRANCH" ] || [ -z "$PR" ] || sq_die "Usa --branch o --pr, no ambos."
case "$PR" in "" | *[!0-9]*) [ -z "$PR" ] || sq_die "--pr debe ser un numero" ;; esac

sq_need_python
sq_make_tmp
sq_detect_project
PROJECT_KEY="${PROJECT_KEY_ARG:-$SQ_PROJECT_KEY}"
if [ -z "$PR" ] && [ -z "$BRANCH" ] && [ "$SQ_GIT_BRANCH" != "HEAD" ]; then
  BRANCH="$SQ_GIT_BRANCH"
fi

sq_resolve_url
if ! sq_resolve_token; then
  sq_warn "No hay token de Sonar: no se pueden leer las condiciones vivas."
  sq_warn "Configura el tuyo con scripts/setup-token.sh (docs/TOKEN.md). Condiciones documentadas: docs/QUALITY-GATE.md"
  exit 3
fi
sq_need_url
sq_need_curl
sq_preflight

PJ="$SQ_SCRIPT_DIR/lib/sonar_json.py"
KEY_ENC="$(sq_urlencode "$PROJECT_KEY")"
SCOPE_Q=""
if [ -n "$PR" ]; then
  SCOPE_Q="pullRequest=$(sq_urlencode "$PR")"
elif [ -n "$BRANCH" ]; then
  SCOPE_Q="branch=$(sq_urlencode "$BRANCH")"
fi

if [ -z "$GATE_NAME" ]; then
  OUT="$SQ_TMP/by-project.json"
  code="$(sq_get "$SQ_URL/api/qualitygates/get_by_project?project=$KEY_ENC" "$OUT")"
  sq_check_http "$code" "$OUT" || exit 2
  GATE_NAME="$(python3 "$PJ" gate-name "$OUT")"
  [ -n "$GATE_NAME" ] || sq_die "Sonar no devolvio el Quality Gate asignado al proyecto."
  sq_msg "Quality Gate asignado a $PROJECT_KEY: $GATE_NAME"
fi

OUT="$SQ_TMP/show.json"
code="$(sq_get "$SQ_URL/api/qualitygates/show?name=$(sq_urlencode "$GATE_NAME")" "$OUT")"
sq_check_http "$code" "$OUT" || exit 2
python3 "$PJ" gate-conditions "$OUT"

if [ "$SOLO_CONDICIONES" -eq 1 ]; then
  exit 0
fi

sq_msg ""
OUT="$SQ_TMP/status.json"
code="$(sq_get "$SQ_URL/api/qualitygates/project_status?projectKey=$KEY_ENC${SCOPE_Q:+&$SCOPE_Q}" "$OUT")"
sq_check_http "$code" "$OUT" || exit 2
rc=0
python3 "$PJ" gate "$OUT" || rc=$?
[ "$rc" -le 1 ] || sq_die "No se pudo interpretar el estado del Quality Gate."
exit "$rc"

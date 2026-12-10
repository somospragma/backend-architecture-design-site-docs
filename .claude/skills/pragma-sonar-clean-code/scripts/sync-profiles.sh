#!/usr/bin/env bash
# Mantiene los perfiles de Sonar del artefacto alineados con el servidor.
#
# Uso:
#   sync-profiles.sh [--profile ID] [--project-key CLAVE] [--apply] [--fecha AAAA-MM-DD]
#   sync-profiles.sh --offline VIEJO.xml NUEVO.xml     (sin red ni token: solo compara dos XML)
#   sync-profiles.sh --list                            (lista los perfiles descubiertos)
#
# Con token descarga api/qualityprofiles/backup?language=<>&qualityProfile=<> de cada perfil
# en profiles/, lo compara con el snapshot (reglas agregadas, quitadas, cambios de parametros y
# de severidad) y propone actualizar profile.json y CHANGELOG.md. Sin --apply no escribe nada.
# Con --project-key (o dentro de un repo de servicio) consulta api/qualityprofiles/search?project=
# para avisar si el perfil realmente asignado al proyecto difiere del que trae el artefacto.
# No se asume ningun sucesor de un perfil deprecated: lo decides tu con lo que ves en Sonar.
#
# Codigos de salida: 0 todo alineado, 1 hay diferencias o perfil distinto, 2 error (nunca se informa
# "diferencias" si no se pudo comparar), 3 sin token, 4 SonarQube inalcanzable (conecta la VPN), 5 fallo TLS.
set -euo pipefail

SQ_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SQ_SCRIPT_DIR/lib/common.sh"

ARTEFACTO_RAIZ="$(cd "$SQ_SCRIPT_DIR/.." && pwd)"
DIFF="$SQ_SCRIPT_DIR/profile-diff.py"
PJ="$SQ_SCRIPT_DIR/lib/sonar_json.py"

usage() { sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

ONLY_ID=""
PROJECT_KEY=""
APPLY=0
FECHA=""
OFFLINE=0
LIST=0
OLD_XML=""
NEW_XML=""

while [ $# -gt 0 ]; do
  case "$1" in
    --profile) [ $# -ge 2 ] || sq_die "--profile requiere un id"; ONLY_ID="$2"; shift 2 ;;
    --project-key) [ $# -ge 2 ] || sq_die "--project-key requiere un valor"; PROJECT_KEY="$2"; shift 2 ;;
    --fecha) [ $# -ge 2 ] || sq_die "--fecha requiere AAAA-MM-DD"; FECHA="$2"; shift 2 ;;
    --apply) APPLY=1; shift ;;
    --list) LIST=1; shift ;;
    --offline)
      [ $# -ge 3 ] || sq_die "--offline requiere dos archivos: VIEJO.xml NUEVO.xml"
      OFFLINE=1; OLD_XML="$2"; NEW_XML="$3"; shift 3 ;;
    --token | --token=*) sq_die "El token no se acepta por argumento (docs/TOKEN.md)." ;;
    -h | --help) usage; exit 0 ;;
    *) sq_die "Argumento desconocido: $1" ;;
  esac
done

sq_need_python

if [ "$LIST" -eq 1 ]; then
  python3 "$DIFF" list
  exit 0
fi

if [ "$OFFLINE" -eq 1 ]; then
  [ -f "$OLD_XML" ] || sq_die "No existe $OLD_XML"
  [ -f "$NEW_XML" ] || sq_die "No existe $NEW_XML"
  rc=0
  python3 "$DIFF" diff "$OLD_XML" "$NEW_XML" || rc=$?
  exit "$rc"
fi

[ -z "$FECHA" ] && FECHA="$(date +%Y-%m-%d)"
sq_make_tmp
sq_resolve_url
if ! sq_resolve_token; then
  sq_warn "Sin token no se puede descargar el perfil. Opciones:"
  sq_warn "  - Configura el tuyo con scripts/setup-token.sh (docs/TOKEN.md)."
  sq_warn "  - O compara dos XML locales: sync-profiles.sh --offline VIEJO.xml NUEVO.xml"
  exit 3
fi
sq_need_url
sq_need_curl
sq_preflight

HAY_DIFERENCIAS=0
ENCONTRADO=0

while IFS="$(printf '\t')" read -r id dir lang name xmlfile; do
  [ -n "$id" ] || continue
  if [ -n "$ONLY_ID" ] && [ "$ONLY_ID" != "$id" ]; then
    continue
  fi
  ENCONTRADO=1
  sq_msg "=== $id ($name, lenguaje $lang) ==="
  nuevo="$SQ_TMP/$id.xml"
  code="$(sq_get "$SQ_URL/api/qualityprofiles/backup?language=$(sq_urlencode "$lang")&qualityProfile=$(sq_urlencode "$name")" "$nuevo")"
  if [ "$code" = "000" ]; then
    sq_check_http "$code" "$nuevo" || true
    sq_die "Error de red: los perfiles NO se compararon con Sonar. No es una diferencia de perfiles."
  fi
  if ! sq_check_http "$code" "$nuevo"; then
    sq_warn "No se pudo descargar el perfil '$name' ($lang). Puede haber cambiado de nombre o no existir ya: revisalo en Sonar."
    HAY_DIFERENCIAS=1
    continue
  fi
  if ! head -c 200 "$nuevo" | grep -q '<profile'; then
    sq_warn "La respuesta no parece un XML de perfil; se omite."
    HAY_DIFERENCIAS=1
    continue
  fi
  rc=0
  python3 "$DIFF" diff "$dir/$xmlfile" "$nuevo" || rc=$?
  case "$rc" in
    0) sq_msg "Alineado con Sonar." ;;
    1)
      HAY_DIFERENCIAS=1
      rc2=0
      if [ "$APPLY" -eq 1 ]; then
        python3 "$DIFF" refresh "$dir" --xml "$nuevo" --fecha "$FECHA" --apply || rc2=$?
      else
        python3 "$DIFF" refresh "$dir" --xml "$nuevo" --fecha "$FECHA" || rc2=$?
      fi
      [ "$rc2" -le 1 ] || sq_die "Fallo al preparar la actualizacion de $id."
      ;;
    *) sq_die "Fallo al comparar $id." ;;
  esac
  sq_msg ""
done < <(python3 "$DIFF" list)

if [ "$ENCONTRADO" -eq 0 ]; then
  sq_die "No hay ningun perfil que coincida con --profile ${ONLY_ID:-<vacio>}."
fi

# Perfil realmente asignado al proyecto (si se indico o si estamos dentro de un repo de servicio).
if [ -z "$PROJECT_KEY" ]; then
  sq_detect_project
  if [ "$SQ_PROJECT_ROOT" != "$ARTEFACTO_RAIZ" ]; then
    PROJECT_KEY="$SQ_PROJECT_KEY"
    sq_msg "Proyecto detectado para verificar perfiles: $PROJECT_KEY (de: $SQ_PROJECT_KEY_SOURCE)"
  fi
fi
if [ -n "$PROJECT_KEY" ]; then
  sq_msg "=== Perfiles asignados al proyecto $PROJECT_KEY ==="
  out="$SQ_TMP/project-profiles.json"
  code="$(sq_get "$SQ_URL/api/qualityprofiles/search?project=$(sq_urlencode "$PROJECT_KEY")" "$out")"
  if [ "$code" = "000" ]; then
    sq_check_http "$code" "$out" || true
    sq_die "Error de red: no se pudo consultar el perfil asignado al proyecto."
  fi
  if sq_check_http "$code" "$out"; then
    while IFS="$(printf '\t')" read -r id dir lang name xmlfile; do
      [ -n "$id" ] || continue
      if [ -n "$ONLY_ID" ] && [ "$ONLY_ID" != "$id" ]; then
        continue
      fi
      rc=0
      python3 "$PJ" profile-check "$out" "$lang" "$name" || rc=$?
      [ "$rc" -ne 1 ] || HAY_DIFERENCIAS=1
    done < <(python3 "$DIFF" list)
  else
    HAY_DIFERENCIAS=1
  fi
fi

if [ "$HAY_DIFERENCIAS" -eq 0 ]; then
  sq_msg "RESULTADO: perfiles alineados con Sonar al $FECHA."
  exit 0
fi
sq_msg "RESULTADO: hay diferencias. Revisa lo propuesto; con --apply se actualizan XML y profile.json."
sq_msg "Despues: python3 scripts/profile-diff.py reindex --apply, y actualiza CHANGELOG.md y docs/PROFILES.md."
exit 1

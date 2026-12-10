#!/usr/bin/env bash
# Busca tokens de SonarQube y credenciales literales antes de commitear o publicar.
#
# Uso:
#   check-no-secrets.sh [RUTA...]     (por defecto, la raiz del artefacto)
#   check-no-secrets.sh --staged      (solo los archivos en el indice de git del repo actual)
#
# Imprime solo ARCHIVO:LINEA y el tipo de patron; NUNCA el texto encontrado.
# Codigos de salida: 0 sin hallazgos, 1 hay hallazgos, 2 error de uso.
#
# Patrones: tokens con prefijo de Sonar (usuario, analisis, proyecto), tokens antiguos de 40
# caracteres hexadecimales asignados a variables de Sonar, asignaciones literales a
# SONARQUBE_TOKEN/SONAR_TOKEN y cabeceras Bearer con valor literal.
set -euo pipefail

SQ_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAIZ_ARTEFACTO="$(cd "$SQ_SCRIPT_DIR/.." && pwd)"

usage() { sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

STAGED=0
RUTAS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --staged) STAGED=1; shift ;;
    -h | --help) usage; exit 0 ;;
    -*) printf 'ERROR: opcion desconocida: %s\n' "$1" >&2; exit 2 ;;
    *) RUTAS+=("$1"); shift ;;
  esac
done

if [ "$STAGED" -eq 1 ]; then
  RUTAS=()
  while IFS= read -r archivo; do
    [ -n "$archivo" ] && RUTAS+=("$archivo")
  done < <(git diff --cached --name-only --diff-filter=ACM)
  if [ "${#RUTAS[@]}" -eq 0 ]; then
    printf 'Sin archivos en el indice de git: nada que revisar.\n'
    exit 0
  fi
elif [ "${#RUTAS[@]}" -eq 0 ]; then
  RUTAS=("$RAIZ_ARTEFACTO")
fi

# Cada patron: nombre|expresion. Las expresiones no coinciden con su propio texto.
PATRONES=(
  'token-prefijado-de-sonar|sq[uap]_[0-9A-Za-z]{20,}'
  'token-hexadecimal-antiguo|(sonar\.(token|login|password)|SONARQUBE_TOKEN|SONAR_TOKEN)[[:space:]]*[=:][[:space:]]*["'"'"']?[0-9a-fA-F]{40}([^0-9a-fA-F]|$)'
  'asignacion-literal-de-token|SONAR(QUBE)?_TOKEN[[:space:]]*=[[:space:]]*["'"'"']?[A-Za-z0-9_]{20,}'
  'bearer-literal|Authorization:[[:space:]]*Bearer[[:space:]]+[A-Za-z0-9_]{30,}'
)

HALLAZGOS=0
for entrada in "${PATRONES[@]}"; do
  nombre="${entrada%%|*}"
  regex="${entrada#*|}"
  for ruta in "${RUTAS[@]}"; do
    [ -e "$ruta" ] || { printf 'ERROR: no existe %s\n' "$ruta" >&2; exit 2; }
    # La salida de grep (que contiene el texto) solo pasa por cut: se imprime archivo:linea.
    while IFS= read -r ubicacion; do
      [ -n "$ubicacion" ] || continue
      printf 'HALLAZGO %s  [%s]\n' "$ubicacion" "$nombre"
      HALLAZGOS=$((HALLAZGOS + 1))
    done < <(grep -rnIE --exclude-dir=.git --exclude-dir=node_modules -e "$regex" "$ruta" 2>/dev/null | cut -d: -f1,2 || true)
  done
done

if [ "$HALLAZGOS" -gt 0 ]; then
  printf '\n%d hallazgo(s). Quita el valor, REVOCA ese token en Sonar (account/security) y usa SONARQUBE_TOKEN, el llavero o un archivo 600.\n' "$HALLAZGOS" >&2
  exit 1
fi
printf 'Sin hallazgos: no se encontraron tokens de Sonar ni credenciales literales.\n'

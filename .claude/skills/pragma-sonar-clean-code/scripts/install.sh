#!/usr/bin/env bash
# Instala la skill pragma-sonar-clean-code en Kiro, Gemini, Claude o GitHub Copilot.
#
# Uso:
#   install.sh [--kiro] [--gemini] [--gemini-cli] [--claude] [--copilot] [--all]
#              [--project DIR] [--dry-run]
#
# Sin opciones instala en Kiro. Destinos globales (por usuario):
#   --kiro        ~/.kiro/skills/pragma-sonar-clean-code
#   --gemini      ~/.gemini/config/skills/pragma-sonar-clean-code   (Gemini / Antigravity)
#   --gemini-cli  ~/.gemini/skills/pragma-sonar-clean-code          (Gemini CLI)
#   --claude      ~/.claude/skills/pragma-sonar-clean-code
#   --copilot     ~/.copilot/skills/pragma-sonar-clean-code
# Con --project DIR instala dentro del proyecto: .kiro/skills, .gemini/skills, .claude/skills
# o .github/skills (Copilot).
#
# Si el destino ya existe NO se pisa: se mueve a ~/.pragma-sonar-clean-code/backups/ (fuera de los
# directorios donde los asistentes descubren skills, para que nunca activen una copia vieja con el mismo name).
# Antes de copiar se ejecuta check-no-secrets.sh sobre el artefacto; si encuentra algo, aborta.
# No se copian metadatos Git, caches, dependencias, salidas, respaldos ni ejemplos negativos.
set -euo pipefail

SQ_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIGEN="$(cd "$SQ_SCRIPT_DIR/.." && pwd)"
NOMBRE="pragma-sonar-clean-code"

usage() { sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 2; }

DESTINOS=()
PROYECTO=""
DRY_RUN=0
QUIERE=""

while [ $# -gt 0 ]; do
  case "$1" in
    --kiro | --gemini | --gemini-cli | --claude | --copilot) QUIERE="$QUIERE ${1#--}"; shift ;;
    --all) QUIERE="$QUIERE kiro gemini claude copilot"; shift ;;
    --project) [ $# -ge 2 ] || die "--project requiere una carpeta"; PROYECTO="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h | --help) usage; exit 0 ;;
    *) die "Argumento desconocido: $1" ;;
  esac
done
[ -n "$QUIERE" ] || QUIERE="kiro"
if [ -n "$PROYECTO" ]; then
  [ -d "$PROYECTO" ] || die "No existe la carpeta de proyecto: $PROYECTO"
  PROYECTO="$(cd "$PROYECTO" && pwd)"
fi

for herramienta in $QUIERE; do
  if [ -n "$PROYECTO" ]; then
    case "$herramienta" in
      kiro) base="$PROYECTO/.kiro/skills" ;;
      gemini | gemini-cli) base="$PROYECTO/.gemini/skills" ;;
      claude) base="$PROYECTO/.claude/skills" ;;
      copilot) base="$PROYECTO/.github/skills" ;;
    esac
  else
    case "$herramienta" in
      kiro) base="$HOME/.kiro/skills" ;;
      gemini) base="$HOME/.gemini/config/skills" ;;
      gemini-cli) base="$HOME/.gemini/skills" ;;
      claude) base="$HOME/.claude/skills" ;;
      copilot) base="$HOME/.copilot/skills" ;;
    esac
  fi
  DESTINOS+=("$base/$NOMBRE")
done

printf 'Comprobando que el artefacto no contiene secretos...\n'
"$SQ_SCRIPT_DIR/check-no-secrets.sh" "$ORIGEN" || die "Se encontraron posibles secretos. No se instala nada."

TS="$(date +%Y%m%d-%H%M%S)"
RESPALDOS="${PRAGMA_SONAR_BACKUP_DIR:-$HOME/.pragma-sonar-clean-code/backups}"
for destino in "${DESTINOS[@]}"; do
  case "$destino/" in "$ORIGEN"/*) die "El destino queda dentro del origen: $destino" ;; esac
  [ "$destino" != "$ORIGEN" ] || die "El destino es el mismo que el origen."
  printf '\n-> %s\n' "$destino"
  if [ -e "$destino" ]; then
    RESPALDO="$RESPALDOS/${destino//\//_}.bak-$TS"
    printf '   ya existe: se respaldara fuera del directorio de skills, en %s\n' "$RESPALDO"
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '   (--dry-run) no se copia nada\n'
    continue
  fi
  mkdir -p "$(dirname "$destino")"
  if [ -e "$destino" ]; then
    mkdir -p "$RESPALDOS"
    mv "$destino" "$RESPALDO"
  fi
  mkdir -p "$destino"
  tar -C "$ORIGEN" \
    --exclude='.git' \
    --exclude='.claude/skills/document-project' \
    --exclude='__pycache__' \
    --exclude='*.pyc' \
    --exclude='.pytest_cache' \
    --exclude='.mypy_cache' \
    --exclude='.ruff_cache' \
    --exclude='.cache' \
    --exclude='node_modules' \
    --exclude='build' \
    --exclude='dist' \
    --exclude='coverage' \
    --exclude='out' \
    --exclude='output' \
    --exclude='outputs' \
    --exclude='_workflow' \
    --exclude='examples/*/malo' \
    --exclude='*.bak' \
    --exclude='*.bak-*' \
    --exclude='.DS_Store' \
    --exclude='.validation*' \
    -cf - . | tar -C "$destino" -xf -
  chmod +x "$destino"/scripts/*.sh "$destino"/scripts/*.py 2>/dev/null || true
  printf '   instalado.\n'
done

printf '\nSiguiente paso: configura TU token con scripts/setup-token.sh (docs/TOKEN.md). Sin token la skill trabaja en modo degradado.\n'

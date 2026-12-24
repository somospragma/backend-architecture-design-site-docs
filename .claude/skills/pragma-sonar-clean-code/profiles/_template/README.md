# Plantilla de perfil

Esta carpeta **no es un perfil**: los scripts ignoran toda carpeta cuyo nombre empiece con `_`. Cópiala para añadir un lenguaje o un perfil de Sonar.

Pasos completos, con un ejemplo en Python: [docs/ADD-A-PROFILE.md](../../docs/ADD-A-PROFILE.md).

Resumen:

1. Copia esta carpeta a `profiles/<lenguaje>-<perfil>/` (minúsculas y guiones).
2. Descarga el XML con tu token (`scripts/sync-profiles.sh` no crea perfiles nuevos; usa `curl` como en la guía) o cópialo del export de Sonar.
3. Rellena `profile.json`: todo lo que dice `REEMPLAZA`.
4. Recalcula conteo, huella y umbrales: `python3 scripts/profile-diff.py refresh profiles/<id> --fecha AAAA-MM-DD --apply`.
5. Regenera el catálogo: `python3 scripts/profile-diff.py reindex --apply`.
6. Escribe `reference.md` con los umbrales y reglas clave del perfil.
7. Corre `tests/run-tests.sh` y `scripts/check-no-secrets.sh`.

No hace falta editar ningún script.

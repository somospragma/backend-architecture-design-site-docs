# Contribuir

Gracias por mejorar la skill. Reglas breves:

1. **Nunca** incluyas tokens, credenciales ni datos de clientes: ni en código, ni en ejemplos, ni en capturas. Corre `scripts/check-no-secrets.sh` antes de cada commit.
2. Los scripts son `bash` 3.2 (macOS) con `set -euo pipefail`, sin arrays asociativos, y deben pasar `shellcheck`. Python 3 solo con biblioteca estándar.
3. Todo cambio de comportamiento lleva un caso en `tests/run-tests.sh`. Corre `tests/run-tests.sh` y debe terminar en 0 fallos.
4. No afirmes cobertura que no tengas. El verificador estático es una aproximación; toda documentación nueva debe decirlo.
5. Perfiles nuevos o actualizados: sigue [docs/PROFILES.md](docs/PROFILES.md) o [docs/ADD-A-PROFILE.md](docs/ADD-A-PROFILE.md) y actualiza el [CHANGELOG](CHANGELOG.md) y las fechas.
6. Documentación en español, frases cortas, voz activa.
7. Commits con [Conventional Commits](https://www.conventionalcommits.org/es/): `feat:`, `fix:`, `docs:`, `chore:`.

La fuente publicada vive en `.claude/skills/pragma-sonar-clean-code` del repositorio `somospragma/backend-architecture-design-site-docs`. Propón allí los cambios, junto con la ficha o documentación hosted afectada.

Ramas: `feat/<tema>` o `fix/<tema>`, con PR a la rama principal del Pragma Hub.

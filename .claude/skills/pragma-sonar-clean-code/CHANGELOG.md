# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/). Las fechas son AAAA-MM-DD.

## [0.1.0] - 2026-11-13

Primera versión del artefacto.

### Agregado

- Skill `pragma-sonar-clean-code`, publicada en `.claude/skills/pragma-sonar-clean-code` del Pragma Hub, con el flujo: leer reglas, respetar umbrales, verificar, consultar Sonar y corregir hasta cero.
- Perfiles con snapshot del 2026-11-13: `java-practicesingsw` (`PracticesIngSw`, 607 reglas) y `typescript-sonarway-ingsw` (`Sonar way - IngSW`, 184 reglas). Estructura extensible con `profiles/_template/`, `profiles/index.json` y la guía `docs/ADD-A-PROFILE.md`.
- `scripts/verificar_umbrales.py`: verificador estático dirigido por perfil, solo biblioteca estándar. Reporta qué reglas del perfil no verifica.
- `scripts/sonar-check.sh` y `scripts/quality-gate.sh`: consulta en vivo de issues, hotspots, Quality Gate y cobertura por proyecto, rama o PR, con paginación.
- `scripts/sync-profiles.sh` y `scripts/profile-diff.py`: comparación de los perfiles con Sonar y modo `--offline`.
- `scripts/setup-token.sh`, `scripts/check-no-secrets.sh` y `scripts/install.sh`.
- `SONARQUBE_URL` es obligatoria para las consultas live: la skill no publica ningún host por defecto.
- Documentación: token, Quality Gate, perfiles, añadir perfiles y límites.
- Pruebas: `tests/run-tests.sh` con un servidor Sonar falso.
- `verificar_umbrales.py`: en archivos de prueba Java, las reglas de tamaño y complejidad salen como AVISO; lee las `sonar.exclusions` literales del proyecto; opciones `--excluir` y `--no-leer-exclusiones`.

### Notas

- El perfil Java `PracticesIngSw` figura DEPRECATED en la interfaz de Sonar (dato del owner). No se asume ningún sucesor.
- Los XML se copiaron de una skill instalada; se verificaron contra el servidor el 2026-11-13 sin diferencias. El owner confirmó que pueden incluirse en este aporte.
- El gate "Quality Gates - Nuevos" se documentó con una captura parcial y una lectura de la API del mismo día.
- La documentación del Hub usa modo `hosted` y conserva páginas equivalentes en español e inglés.

# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/). Las fechas son AAAA-MM-DD.

## [0.3.0] - 2026-12-10
### Agregado
- Comprobación previa de alcance (`/api/system/status`, `SONARQUBE_PREFLIGHT_TIMEOUT`, 10 s) en `sonar-check.sh`, `quality-gate.sh`, `sync-profiles.sh` y `setup-token.sh --status`. Sin respuesta avisa que hace falta la VPN y sale con `4`; un fallo TLS sale con `5` y remite a `SONARQUBE_CA_BUNDLE`; HTTP 401/403 sale con `2`. Instrucción equivalente en `SKILL.md`, documentación hosted ES/EN y pruebas con el servidor falso.
### Corregido
- La detección de DES, 3DES, AES/ECB, RC2/RC4, MD5, SHA-1 y `createHash` ya no depende de mayúsculas y minúsculas en el nombre del algoritmo.
- `install.sh` guarda los respaldos en `~/.pragma-sonar-clean-code/backups/`, fuera de los directorios de skills, para que ningún asistente active una copia vieja.
- `sync-profiles.sh` sin red sale con `4` (antes `2`).

## [0.2.0] - 2026-12-10
Incorpora a la skill lo que tenía `java-sonarqube-bancolombia` y no tenía esta, y corrige tres defectos hallados al validar el PR.
### Agregado
- El verificador comprueba algoritmos débiles (`DES`, `3DES`, `RC4`, `MD5`, `SHA-1`, `ECB` y `AES` sin modo), CORS con `"*"`, `catch (Throwable)` y, como AVISO, CSRF desactivado, SQL concatenado, `Runtime.exec` con argumento no literal, secretos literales, `new Random()`, `createHash('md5')` y saltos dentro de `finally` en TypeScript. Cobertura estática: 42 de 607 reglas Java y 15 de 184 reglas TypeScript.
- `forbidden` admite `text: true` (buscar dentro de los literales) y `level: "AVISO"` (heurística). Todas las claves se verificaron contra el XML del perfil.
- La descripción del `SKILL.md` lista cuándo activar la skill. El `SKILL.md` incluye la tabla de las 7 reglas propias de Bancolombia y los umbrales S6203 y S110.
- `reference.md` de Java con alternativas por regla y la tabla de lo que comprueba el verificador; el de TypeScript, igual.
- Pruebas para cada regla nueva, con un caso malo y uno bueno.
### Corregido
- `tests/run-tests.sh` ya no falla en una copia instalada que se usó antes: los scripts de Python no escriben `__pycache__`.
- `sync-profiles.sh` termina con un código de error (hoy `4` si no alcanza el servidor) y no dice «hay diferencias» cuando no puede consultar Sonar. Antes terminaba con `1` y decía «hay diferencias».
- `--cobertura` imprime la fecha del informe y avisa cuando el código fuente es más reciente.
### Notas
- Las coincidencias de `TrustStrategy` y `X509TrustManager` se buscan por nombre: Sonar confirma si la implementación es permisiva.
- No se copió contenido de `check-sonar-issues.sh` ni se incluyó ningún acceso.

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

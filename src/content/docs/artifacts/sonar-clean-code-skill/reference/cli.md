---
title: Referencia de la CLI
description: Comandos, opciones y códigos de salida de todos los scripts públicos del artefacto.
sidebar:
  order: 1
---

Ejecuta los comandos desde `.claude/skills/pragma-sonar-clean-code` en el [repositorio del Pragma Hub](https://github.com/somospragma/backend-architecture-design-site-docs), salvo que se indique otra ruta. `jhcaraba-pragma` mantiene esta fuente.

## install.sh

Instala una copia completa de la skill. Sin opción instala en Kiro.

```bash
scripts/install.sh --kiro --claude
scripts/install.sh --all --dry-run
scripts/install.sh --copilot --project /ruta/proyecto
```

| Opción | Efecto |
|---|---|
| `--kiro` | Instala para Kiro. |
| `--gemini` | Instala para Gemini / Antigravity. |
| `--gemini-cli` | Instala para Gemini CLI. |
| `--claude` | Instala para Claude. |
| `--copilot` | Instala para GitHub Copilot. |
| `--all` | Selecciona Kiro, Gemini, Claude y Copilot. |
| `--project DIR` | Usa una instalación local al proyecto. |
| `--dry-run` | Muestra acciones sin copiar. |
| `-h`, `--help` | Muestra ayuda. |

Códigos: `0` cuando termina; `2` para argumentos, destinos o control de secretos inválidos.

## verificar_umbrales.py

Revisa archivos locales sin red.

```bash
python3 scripts/verificar_umbrales.py --raiz . --cobertura --detalle
```

| Opción | Por defecto | Efecto |
|---|---|---|
| `--raiz RUTA` | directorio actual | Define la raíz. |
| `--perfil ID[,ID]` | autodetección | Fuerza perfiles. |
| `--perfiles-dir DIR` | `profiles/` | Usa otro catálogo de perfiles. |
| `--xml ARCHIVO` | XML del perfil | Usa otro XML con un único perfil. |
| `--solo-main` | no | Omite pruebas. |
| `--excluir GLOB` | vacío | Agrega una exclusión Ant; es repetible. |
| `--no-leer-exclusiones` | no | Ignora `sonar.exclusions` literales. |
| `--cobertura` | no | Lee JaCoCo o lcov y exige la cobertura general del perfil. |
| `--detalle` | no | Muestra cada hallazgo. |
| `--listar-no-verificables` | no | Lista las reglas que no cubre. |
| `--json ARCHIVO` | sin salida JSON | Guarda el informe. |

Códigos: `0` sin errores; `1` con errores o cobertura general baja; `2` por uso, perfil o entrada inválida. Los avisos no cambian el código.

## sonar-check.sh

Consulta el último análisis live. Necesita `SONARQUBE_URL` con la URL HTTPS de tu servidor y tu acceso personal.

```bash
scripts/sonar-check.sh
scripts/sonar-check.sh my-project --branch main --min-coverage 90 --max 50
scripts/sonar-check.sh my-project --pr 42
```

| Opción | Por defecto | Efecto |
|---|---|---|
| `PROJECT_KEY` | detección automática | Define el proyecto. |
| `--branch RAMA` | rama Git | Consulta una rama. |
| `--pr NUMERO` | sin valor | Consulta un PR; no se combina con `--branch`. |
| `--min-coverage N` | `SONAR_MIN_COVERAGE` o `90` | Exige cobertura general live. |
| `--max N` | `30` | Limita el detalle mostrado. |
| `--raiz DIR` | raíz Git | Define dónde corre el fallback offline. |

Códigos: `0` limpio; `1` con pendientes o con errores offline; `2` para uso, falta de `SONARQUBE_URL`, red, autenticación o respuesta inválida; `3` sin credencial y con fallback offline limpio; `4` SonarQube inalcanzable (timeout, DNS o conexión rechazada): conecta la VPN o la red corporativa; `5` fallo TLS del certificado: usa `SONARQUBE_CA_BUNDLE`.

## quality-gate.sh

Lee el gate asignado, sus condiciones vivas y el estado.

```bash
scripts/quality-gate.sh my-project --branch main
scripts/quality-gate.sh my-project --pr 42
scripts/quality-gate.sh --name "Quality Gates - Nuevos" --solo-condiciones
```

Opciones: `PROJECT_KEY`, `--branch RAMA`, `--pr NUMERO`, `--name NOMBRE_GATE`, `--solo-condiciones`, `-h` y `--help`. Códigos: `0` gate en `OK` o solo condiciones; `1` gate fallido; `2` error; `3` sin credencial; `4` SonarQube inalcanzable (timeout, DNS o conexión rechazada): conecta la VPN o la red corporativa; `5` fallo TLS del certificado: usa `SONARQUBE_CA_BUNDLE`.

## sync-profiles.sh

Compara perfiles con el servidor o dos XML locales.

```bash
scripts/sync-profiles.sh --list
scripts/sync-profiles.sh --profile java-practicesingsw --project-key my-project
scripts/sync-profiles.sh --offline anterior.xml nuevo.xml
scripts/sync-profiles.sh --apply --fecha AAAA-MM-DD
```

| Opción | Efecto |
|---|---|
| `--profile ID` | Limita la operación a un perfil. |
| `--project-key CLAVE` | Comprueba el perfil asignado al proyecto. |
| `--apply` | Aplica el XML y actualiza `profile.json`. |
| `--fecha AAAA-MM-DD` | Define la fecha del snapshot. |
| `--offline VIEJO NUEVO` | Compara dos XML sin red. |
| `--list` | Lista los perfiles descubiertos. |

Códigos: `0` alineado; `1` con diferencias; `2` error, incluido un error de red (en ese caso no compara nada); `3` sin credencial en modo live; `4` SonarQube inalcanzable (timeout, DNS o conexión rechazada): conecta la VPN o la red corporativa; `5` fallo TLS del certificado: usa `SONARQUBE_CA_BUNDLE`.

## profile-diff.py

Mantiene metadatos sin acceder a la red.

```bash
python3 scripts/profile-diff.py list --json
python3 scripts/profile-diff.py diff anterior.xml nuevo.xml --limite 20
python3 scripts/profile-diff.py refresh profiles/java-practicesingsw --fecha AAAA-MM-DD --apply
python3 scripts/profile-diff.py reindex --apply
```

La opción global `--perfiles-dir DIR` cambia el catálogo. `list` acepta `--json`; `diff` acepta `--json` y `--limite`; `refresh` acepta `--xml`, `--fecha` y `--apply`; `reindex` acepta `--apply`. Códigos: `0` sin diferencias o actualización completa; `1` con diferencias o propuesta no aplicada; `2` por uso o lectura inválida.

## setup-token.sh

Guarda o comprueba el acceso personal sin aceptarlo como argumento.

```bash
scripts/setup-token.sh --dry-run
scripts/setup-token.sh --store keychain
scripts/setup-token.sh --store file --no-validate
scripts/setup-token.sh --status
```

| Opción | Efecto |
|---|---|
| `--store auto|keychain|file` | Elige el almacén. |
| `--dry-run` | No pide datos, no usa red y no escribe. |
| `--status` | Informa la fuente y valida el acceso. |
| `--no-validate` | Guarda sin consultar el servidor. |

Códigos: `0` correcto; `1` cuando `--status` encuentra un valor rechazado; `2` por uso, validación o almacenamiento fallido; `3` cuando `--status` no encuentra configuración; `4` y `5` en `--status` con el mismo significado que arriba.

## check-no-secrets.sh

Busca patrones de credenciales sin imprimir el valor.

```bash
scripts/check-no-secrets.sh
scripts/check-no-secrets.sh ruta-a-revisar
scripts/check-no-secrets.sh --staged
```

Códigos: `0` sin hallazgos; `1` con hallazgos; `2` por uso o ruta inválida.

## Scripts internos y pruebas

`scripts/lib/common.sh`, `scripts/lib/perfiles.py` y `scripts/lib/sonar_json.py` son soporte interno. No forman una API estable. Ejecuta la suite completa con:

```bash
env -u SONARQUBE_TOKEN tests/run-tests.sh
```

`tests/mock_sonar.py` levanta un servidor HTTPS local durante la suite. No consulta SonarQube real. `tests/run-tests.sh` devuelve `0` si no hay fallos y un código distinto de cero si algún caso falla.

Ningún script acepta una credencial con `--token`.
## Comprobación previa de alcance y códigos 4 y 5
Antes de cada consulta live, `sonar-check.sh`, `quality-gate.sh`, `sync-profiles.sh` y `setup-token.sh --status` llaman a `<SONARQUBE_URL>/api/system/status` con un límite corto (`SONARQUBE_PREFLIGHT_TIMEOUT`, `10` segundos por defecto). Si no responde, el script muestra «No se pudo alcanzar SonarQube en <URL>. Este servidor suele requerir VPN o red corporativa: conecta la VPN y vuelve a intentarlo.» y termina con `4`. Un error de certificado termina con `5` y remite a `SONARQUBE_CA_BUNDLE`; nunca se sugiere desactivar la verificación TLS. Un HTTP `401` o `403` termina con `2` y pide revisar el token. Con HTTP `200` el script continúa.

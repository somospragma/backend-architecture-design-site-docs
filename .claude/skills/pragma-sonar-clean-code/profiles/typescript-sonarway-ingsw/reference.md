# Referencia del perfil TypeScript: Sonar way - IngSW

Snapshot del 2026-11-13. Tipos, severidades y parámetros salen de [`Sonar_way_IngSW_ts.xml`](Sonar_way_IngSW_ts.xml) en esta carpeta. Si Sonar cambió algo después, manda Sonar: ejecuta `scripts/sync-profiles.sh` ([procedimiento](../../docs/PROFILES.md)).

## Resumen del snapshot

| Dato | Valor |
|---|---|
| Lenguaje en Sonar | `ts` |
| Reglas activas | 184, todas del repositorio `typescript` |
| Por tipo | 84 code smells, 34 bugs, 13 vulnerabilidades, 53 security hotspots |
| Por severidad | 10 BLOCKER, 52 CRITICAL, 73 MAJOR, 48 MINOR, 1 INFO |
| Aplica a | Aplicaciones Angular y microfrontends, y servicios TypeScript (por ejemplo Node.js o NestJS) |

El perfil `Sonar way - IngSW` también existe en Sonar para `js`, `web` (HTML) y `css`, según la skill de origen. Esos XML no están en este snapshot; añádelos con [ADD-A-PROFILE.md](../../docs/ADD-A-PROFILE.md).

## Umbrales

| Regla | Parámetro | Valor | Qué limita | Cómo corregirlo |
|---|---|---|---|---|
| S138 | `max` | 35 | Líneas por función | Extrae métodos privados, servicios o pipes |
| S104 | `maximum` | 750 | Líneas por archivo | Divide componentes en hijos o mueve lógica a servicios |
| S107 | `maximumFunctionParameters` | 7 | Parámetros por función | Agrupa en una interfaz |
| S1541 | `Threshold` | 10 | Complejidad ciclomática | Simplifica ramas, ternarios y operadores |
| S3776 | `threshold` | 15 | Complejidad cognitiva | Cláusulas guarda, menos anidamiento |
| S1067 | `max` | 3 | Operadores condicionales por expresión | Variables booleanas intermedias |
| S1479 | `maximum` | 10 | Casos de un `switch` | `Record<string, Function>` o mapa de estrategias |
| S2999 | `considerJSDoc` | `false` | Si JSDoc cuenta para tipar | Sin cambios |
| S5604 | `permissions` | `geolocation` | Permisos del navegador vigilados | Revisa cada solicitud |
| S5693 | `standardSizeLimit` / `fileUploadSizeLimit` | 2000000 / 8000000 | Bytes de payload estándar / de subida | Limita el tamaño |

Nombres (`format` en el XML):

| Regla | Elemento | Patrón |
|---|---|---|
| S100 | Funciones y métodos | `^[_a-z][a-zA-Z0-9]*$` |
| S101 | Clases | `^[A-Z][a-zA-Z0-9]*$` |
| S117 | Variables y parámetros | `^[_$A-Za-z][$A-Za-z0-9]*$\|^[_$A-Z][_$A-Z0-9]+$` |

## Seguridad web y Angular

Tipo y severidad según el XML.

| Regla | Tipo / severidad | Qué vigila | Qué hacer |
|---|---|---|---|
| S2068 | Security hotspot / BLOCKER | Credenciales literales (palabras `password, pwd, passwd`) | Nada literal en `.ts`; resuelve en ejecución o por backend |
| S6268 | Security hotspot / BLOCKER | Desactivar la sanitización de Angular (`bypassSecurityTrust*`) | Evítalo; si es inevitable, audita la fuente y documenta la revisión |
| S6265, S6317, S6321 | Hotspot BLOCKER / vulnerabilidad CRITICAL / vulnerabilidad MINOR | Reglas de seguridad de configuración en la nube; no son reglas de DOM ni de `innerHTML` | Lee la descripción de cada una en Sonar |
| S2755 | Vulnerabilidad / BLOCKER | Parsers XML vulnerables a XXE | Desactiva entidades externas |
| S5604 | Security hotspot / MAJOR | Permisos del navegador | Pide solo lo necesario |
| S5693 | Security hotspot / MAJOR | Tamaño de peticiones | Respeta 2 MB estándar y 8 MB de subida |

Bugs y code smells a vigilar: S1143 (bug / CRITICAL, saltos `return`/`throw`/`break` dentro de `finally`), S1186 (code smell / CRITICAL, funciones vacías sin comentario), S121 (code smell / CRITICAL, llaves en `if`/`for`), S125 (código comentado).

## Qué comprueba el verificador offline
Lee [`profile.json`](profile.json), campo `forbidden`. `bypassSecurityTrust*` (S6268) y `eval()` (S1523) salen como ERROR. `createHash('md5')` o `createHash('sha1')` (S4790) y un `return`, `throw`, `break` o `continue` dentro de `finally` (S1143) salen como AVISO: son heurísticas. Las credenciales literales (S2068) también salen como AVISO. No detecta funciones vacías, código comentado ni flujo de datos. Detalle en [LIMITS.md](../../docs/LIMITS.md).
## Cobertura

Karma, Jest o Vitest con salida `coverage/lcov.info`. La meta del equipo es 90 % a 100 % ([QUALITY-GATE.md](../../docs/QUALITY-GATE.md)). `verificar_umbrales.py --cobertura` calcula líneas y ramas desde `lcov.info`.

## Límites de este documento

El verificador estático cubre una fracción de las 184 reglas. Lo demás solo lo ve Sonar. Detalle en [LIMITS.md](../../docs/LIMITS.md).

---
name: pragma-sonar-clean-code
description: >-
  Escribe, modifica, refactoriza, migra y audita código Java (Spring Boot reactivo con Gradle, perfil
  PracticesIngSw) y TypeScript/Angular (perfil Sonar way - IngSW) para que cumpla con el SonarQube de
  Bancolombia con cero code smells, cero bugs, cero vulnerabilidades, cero security hotspots por revisar
  y cobertura de 90 % a 100 %. Aplica las reglas propias de Bancolombia (sin block(), blockLast() ni
  Thread.sleep(), sin TLS inseguro, sin secretos literales, criptografía y CORS seguros), lee los
  umbrales del perfil antes de escribir, verifica de forma estática y offline, y consulta Sonar en vivo
  con el token personal del usuario. Úsala SIEMPRE que el usuario pida escribir, modificar, refactorizar,
  migrar, revisar o auditar código Java o TypeScript/Angular de un servicio o microfrontend de
  Bancolombia, o pida revisar Quality Gate, code smells, security hotspots o cobertura en Sonar.
  Extensible a otros lenguajes con nuevos perfiles.
---

# Pragma Sonar Clean Code

Objetivo: que el código llegue a Sonar sin nada que corregir.

| Indicador | Meta |
|---|---|
| Code smells, bugs, vulnerabilidades | **0** |
| Security hotspots por revisar | **0** |
| Quality Gate | OK |
| Cobertura (líneas y ramas, fórmula de Sonar) | **90 % a 100 %** |

Los perfiles tienen fecha: **snapshot 2026-11-13** (Java `PracticesIngSw`, 607 reglas; TypeScript `Sonar way - IngSW`, 184 reglas). Si pasó más de un mes, avisa al usuario y propón `scripts/sync-profiles.sh` ([docs/PROFILES.md](docs/PROFILES.md)). El perfil Java figura DEPRECATED en Sonar: no asumas su sucesor.

Las rutas de este documento son relativas a la carpeta donde está este `SKILL.md`.

## Reglas sobre el token (obligatorias)

- **No pidas el token al usuario, no lo leas de archivos de configuración y no lo imprimas, copies ni registres**, ni siquiera parcialmente. Tampoco lo pases por argumentos de línea de comandos ni lo pongas en un prompt, un commit o una captura.
- Los scripts lo resuelven solos desde `SONARQUBE_TOKEN`, el llavero o `~/.config/sonarqube-bancolombia/token` (permisos 600). Tú solo ejecutas los scripts.
- Si el script avisa que no hay token, **pide al usuario que lo configure él mismo** en su terminal con `scripts/setup-token.sh` y que siga [docs/TOKEN.md](docs/TOKEN.md) (generar un User Token propio en `<SONARQUBE_URL>/account/security`, con la URL de su servidor). Mientras tanto trabaja en modo degradado y dilo.
- Si el script avisa que falta `SONARQUBE_URL`, pide al usuario que la defina con la URL HTTPS de su servidor SonarQube (la de `sonar.host.url` en su pipeline). No la adivines ni la busques en archivos de configuración de otras herramientas.
- Si el usuario pega un token en el chat, no lo uses. Dile que lo revoque en la página de seguridad de Sonar y que genere otro.
- Nunca escribas un token, ni uno de ejemplo con forma real, en el código, en la documentación ni en configuración versionada.

## Flujo de trabajo

### 1. Antes de escribir código

1. Identifica el perfil por el lenguaje: `.java` y Gradle usan `profiles/java-practicesingsw/`, `.ts` y Angular usan `profiles/typescript-sonarway-ingsw/`. Lista los disponibles con `scripts/sync-profiles.sh --list`.
2. Lee `reference.md` del perfil: umbrales, reglas propias y seguridad. Los valores exactos salen del XML del perfil.
3. Diseña con esos umbrales en la mano: métodos cortos, pocos parámetros, poca complejidad. Es más barato que corregir después.

### 2. Mientras escribes

Aplica los umbrales de abajo. Escribe también las pruebas: sin ellas la cobertura de 90 % no se alcanza.

### 3. Verifica de forma estática (offline, sin token)

```bash
python3 scripts/verificar_umbrales.py --raiz <raiz-del-proyecto> --cobertura
```

Detecta los perfiles aplicables, lee los umbrales del XML y sale con 1 si hay errores. Corrige hasta que salga con 0.
Qué detecta además de los umbrales (la lista exacta está en `profiles/<perfil>/profile.json`, campo `forbidden`; todo lo marcado AVISO es una heurística):
- Java, ERROR: `.block(`, `.blockLast(`, `Thread.sleep(`, `InsecureTrustManagerFactory`, `NoopHostnameVerifier`, `TrustStrategy`, `X509TrustManager`, `Cipher.getInstance` con `DES`, `DESede`, `RC4`, `ECB` o `AES` sin modo, `MessageDigest` con `MD5` o `SHA-1`, `allowedOrigins("*")` y `catch (Throwable)`.
- Java, AVISO: CSRF desactivado, SQL concatenado en la llamada, `Runtime.exec` con argumento no literal, secretos literales, `new Random()` y `Math.random()`.
- TypeScript: `bypassSecurityTrust*` y `eval()` como ERROR; `createHash('md5')` y saltos dentro de `finally` como AVISO.
- No detecta `catch` vacíos, cierre de recursos, nulos, flujo de datos ni secretos fuera de `.java` y `.ts` ([docs/LIMITS.md](docs/LIMITS.md)). Que el verificador salga limpio no prueba que esos puntos estén bien: revísalos tú con el checklist.

Cómo trata las pruebas y las exclusiones, para que no persigas hallazgos que Sonar no reporta:
- En Java, las reglas de tamaño y complejidad (S138, S103, S104, S107, S1142, S1541, S1067, S134, S1448, S1820, S1200) salen como AVISO en `src/test`. Siguen como ERROR las credenciales, las APIs prohibidas y los nombres de prueba. Si una prueba trae un AVISO, confirma en Sonar antes de refactorizarla.
- Lee las `sonar.exclusions` literales de `build.gradle`, `build.gradle.kts` o `sonar-project.properties` y omite esos archivos (por ejemplo `**/deployment/**`). Lo ves en la línea "Exclusiones aplicadas". Añade más con `--excluir '<patrón>'`, o desactiva la lectura con `--no-leer-exclusiones`.
- No edites archivos generados ni ignorados por git, ni renombres un runner de pruebas de aceptación, solo para silenciar este verificador. `--solo-main` omite todas las pruebas. Lee siempre el bloque final del informe: dice cuántas reglas del perfil **no** se pueden verificar de forma estática. No presentes el resultado como "cumple el perfil completo".

### 4. Consulta Sonar en vivo

```bash
scripts/sonar-check.sh                     # proyecto y rama actuales
scripts/sonar-check.sh <PROJECT_KEY> --branch <rama>
scripts/sonar-check.sh <PROJECT_KEY> --pr <numero>
```

Muestra Quality Gate, issues, hotspots y cobertura. Sale con 0 solo si todo está limpio. Con 3 significa "sin token, Sonar no se consultó". Con 4 el servidor no es alcanzable: **avisa al usuario que conecte la VPN o la red corporativa y vuelva a intentarlo**, y mientras tanto sigue con el verificador estático offline (paso 3), aclarando que Sonar no se consultó. Con 5 es un fallo del certificado TLS: indícale `SONARQUBE_CA_BUNDLE` y nunca propongas desactivar la verificación. Estos códigos valen también para `quality-gate.sh`, `sync-profiles.sh` y `setup-token.sh --status`. Las condiciones del gate: `scripts/quality-gate.sh`.

Sonar solo ve lo que el pipeline ya analizó en esa rama o PR ([docs/LIMITS.md](docs/LIMITS.md)). Si acabas de cambiar código, dile al usuario que debe subirlo y esperar el análisis.

### 5. Corrige hasta cero

Repite 3 y 4. Para cada hallazgo, corrige la causa, no el síntoma: no desactives reglas, no agregues `@SuppressWarnings` ni `// NOSONAR` sin que el usuario lo pida y lo justifique, y no bajes umbrales. Los hotspots se corrigen o los revisa una persona en Sonar: nunca los marques tú como seguros.

### 6. Ramas y PR

- Trabaja en la rama de la tarea; no cambies de rama, no hagas push ni abras el PR por tu cuenta.
- Para ver el estado de un PR usa `--pr <numero>`. En un PR el gate evalúa código nuevo (`new_*`); en una rama, el código completo.
- Antes de commitear o pedir revisión corre `scripts/check-no-secrets.sh` (con `--staged` sobre lo preparado). Si encuentra algo, no commitees: avisa al usuario para que revoque el token.

## Umbrales: Java (`PracticesIngSw`)

| Regla | Límite | Regla | Límite |
|---|---|---|---|
| S138 líneas por método | 30 | S1541 complejidad ciclomática | 10 |
| S103 caracteres por línea | 120 | S3776 complejidad cognitiva | 15 |
| S104 líneas por archivo | 750 | S1448 métodos por clase | 35 |
| S107 parámetros | 4 (constructores 20) | S1820 campos por clase | 20 |
| S1142 retornos por método | 3 | S1200 clases acopladas | 20 |
| S134 anidamiento | 5 | S1479 casos de `switch` | 9 |
| S1067 operadores condicionales | 5 | S1192 literal repetido | 3 veces |
| S6203 líneas en un bloque de texto | 5 | S110 niveles de herencia | 5 |

Prohibido: las 7 reglas propias de Bancolombia, que bloquean el pipeline (detalle en `profiles/java-practicesingsw/reference.md`):
| Clave de la regla | Prohibido |
|---|---|
| `reactive_avoid_block` | `Mono.block()` y `block(Duration)` |
| `reactive_avoid_block_last` | `Flux.blockLast()` |
| `java_avoid_thread_sleep` | `Thread.sleep()` |
| `java_reactive_avoid_insecure_trust_manager_factory` | `InsecureTrustManagerFactory` |
| `java_avoid_nooph_hostname_verifier_usage` | `NoopHostnameVerifier` |
| `java_avoid_trust_strategy_overriding` | sobrescribir `TrustStrategy` para aceptar cualquier certificado |
| `java_avoid_x509_trust_manager` | `X509TrustManager` propio con `checkServerTrusted` vacío |

Checklist Java:

- [ ] Sin `.block()`, `.blockLast()` ni `Thread.sleep()`: cadena reactiva con `map`, `flatMap`, `zip`, `then`, `Mono.delay`.
- [ ] Sin TLS inseguro. Los certificados se resuelven con el truststore de la JVM.
- [ ] Sin credenciales, tokens ni claves literales: variables de entorno o gestor de secretos.
- [ ] Consultas parametrizadas; sin concatenar SQL ni comandos (`SQL_INJECTION`, `COMMAND_INJECTION`).
- [ ] CORS con orígenes explícitos, sin `allowedOrigins("*")`; CSRF solo se desactiva en una API sin estado con token (`PERMISSIVE_CORS`, `SPRING_CSRF_PROTECTION_DISABLED`).
- [ ] `SecureRandom` para tokens, claves e IV; nada de `new Random()` en código de seguridad.
- [ ] Al capturar `InterruptedException`, reinterrumpe el hilo con `Thread.currentThread().interrupt()`.
- [ ] Sin `null` sin validar: `Optional`, `Objects.requireNonNull` o colecciones vacías en lugar de `null`.
- [ ] Criptografía: `AES/GCM/NoPadding` y SHA-256 o superior; nada de DES, 3DES, MD5, SHA-1 ni ECB.
- [ ] `try-with-resources` para todo `AutoCloseable`; sin `catch` vacíos ni `Throwable`; al envolver una excepción, pasa la causa.
- [ ] Literales repetidos 3 veces o más a constantes; números mágicos nombrados; sin imports con comodín ni sin usar.
- [ ] Dependencias `private final`; más de 4 parámetros a un objeto de dominio.
- [ ] Pruebas que verifican comportamiento (aserciones, `StepVerifier`), con cobertura ≥ 90 % (JaCoCo: `./gradlew clean test jacocoMergedReport`).

## Umbrales: Angular / TypeScript (`Sonar way - IngSW`)

| Regla | Límite | Regla | Límite |
|---|---|---|---|
| S138 líneas por función | 35 | S1067 operadores condicionales | 3 |
| S104 líneas por archivo | 750 | S1479 casos de `switch` | 10 |
| S107 parámetros | 7 | S100 funciones | `^[_a-z][a-zA-Z0-9]*$` |
| S1541 complejidad ciclomática | 10 | S101 clases | `^[A-Z][a-zA-Z0-9]*$` |
| S3776 complejidad cognitiva | 15 | S117 variables | camelCase o UPPER_SNAKE_CASE |

Checklist Angular/TypeScript:

- [ ] Sin `bypassSecurityTrust*` ni HTML sin sanitizar; si es inevitable, lo audita una persona.
- [ ] Sin contraseñas ni secretos en `.ts`; configuración pública en `environment`, secretos resueltos por el backend.
- [ ] Sin `return`, `throw`, `break` ni `continue` dentro de `finally`.
- [ ] Sin funciones, constructores ni bloques vacíos sin comentario que lo justifique.
- [ ] Sin código comentado.
- [ ] Sin `createHash('md5')` ni `createHash('sha1')`: SHA-256 o superior.
- [ ] Funciones cortas y planas; `switch` grandes a `Record<string, ...>`.
- [ ] Pruebas con cobertura ≥ 90 % (`coverage/lcov.info`).

## Qué decir al terminar

Informa lo que ejecutaste y su salida: verificador estático (errores, avisos y cuántas reglas no verifica), consulta a Sonar (o que no se hizo por falta de token) y cobertura. No afirmes "cero issues" si no consultaste Sonar sobre ese código ya analizado.

## Más información

- [README.md](README.md): instalación y ejemplo de uso.
- [docs/TOKEN.md](docs/TOKEN.md): crear y guardar tu token.
- [docs/QUALITY-GATE.md](docs/QUALITY-GATE.md): condiciones y meta del equipo.
- [docs/PROFILES.md](docs/PROFILES.md): fechas, mantenimiento y perfil deprecated.
- [docs/ADD-A-PROFILE.md](docs/ADD-A-PROFILE.md): añadir otro lenguaje.
- [docs/LIMITS.md](docs/LIMITS.md): qué no cubre.

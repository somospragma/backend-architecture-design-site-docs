# Referencia del perfil Java: PracticesIngSw

Snapshot del 2026-11-13. Los tipos, severidades y parámetros salen del archivo [`PracticesIngSw.xml`](PracticesIngSw.xml) de esta carpeta, no de la memoria de nadie. Si Sonar cambió algo después de esa fecha, manda Sonar: ejecuta `scripts/sync-profiles.sh` ([procedimiento](../../docs/PROFILES.md)).

> **Perfil marcado DEPRECATED.** La interfaz de Sonar muestra este perfil como deprecated (dato aportado por el owner el 2026-11-13). Antes de confiar en este snapshot, confirma cuál perfil tiene asignado tu proyecto y si existe un sucesor. Este artefacto no asume cuál es.

## Resumen del snapshot

| Dato | Valor |
|---|---|
| Lenguaje en Sonar | `java` |
| Reglas activas | 607 |
| Por tipo | 306 code smells, 156 bugs, 107 vulnerabilidades, 38 security hotspots |
| Por severidad | 52 BLOCKER, 139 CRITICAL, 263 MAJOR, 139 MINOR, 14 INFO |
| Por repositorio de reglas | `java` 513, `findsecbugs` 68, `findbugs` 19, `fb-contrib` 6, `mutation.analysis.java` 1 |
| Aplica a | Microservicios Java con Spring Boot reactivo (WebFlux), Project Reactor, arquitectura limpia/hexagonal y construcción con Gradle |

El perfil `PracticesIngSw` también existe para el lenguaje `gradle` (10 reglas según la skill de origen). Ese XML no está en este snapshot; si lo necesitas, sigue [ADD-A-PROFILE.md](../../docs/ADD-A-PROFILE.md) con `language=gradle`.

## Umbrales de tamaño y complejidad

El verificador estático lee estos valores del XML. Superarlos genera un hallazgo en Sonar.

| Regla | Parámetro | Valor | Qué limita | Cómo corregirlo |
|---|---|---|---|---|
| S138 | `max` | 30 | Líneas por método | Extrae métodos privados con un nombre que diga qué hacen |
| S103 | `maximumLineLength` | 120 | Caracteres por línea | Parte la línea; apunta a 100 |
| S104 | `Max` | 750 | Líneas por archivo | Divide la clase por responsabilidad |
| S107 | `max` / `constructorMax` | 4 / 20 | Parámetros por método / constructor | Agrupa en un objeto de dominio o `record` |
| S1142 | `max` | 3 | `return` por método | Combina salidas o usa `switch` como expresión |
| S134 | `max` | 5 | Niveles de anidamiento | Usa cláusulas guarda |
| S1541 | `Threshold` | 10 | Complejidad ciclomática | Extrae ramas a métodos |
| S3776 | `Threshold` | 15 | Complejidad cognitiva | Reduce anidamiento y condiciones compuestas |
| S1067 | `max` | 5 | Operadores condicionales por expresión | Extrae variables o métodos booleanos |
| S1448 | `maximumMethodThreshold` | 35 | Métodos por clase (cuenta no públicos) | Divide la clase |
| S1820 | `maximumFieldThreshold` | 20 | Campos por clase (cuenta no públicos) | Agrupa estado en objetos de valor |
| S1200 | `max` | 20 | Clases de las que depende una clase | Extrae mapeos y adaptadores |
| S3030 | `threshold` | 15 | Líneas `import static` por archivo (los imports normales no cuentan) | Evita depender de demasiados miembros estáticos |
| S1479 | `maximum` | 9 | Casos de un `switch` | Usa polimorfismo o un mapa de estrategias |
| S6203 | `MaximumNumberOfLines` | 5 | Líneas máximas que la regla permite (regla sobre text blocks; lee su descripción en Sonar) | Extrae el contenido a un recurso o constante |
| S110 | `max` | 5 | Niveles de herencia | Prefiere composición |
| S1192 | `threshold` | 3 | Repeticiones de un mismo literal | Constante `private static final` |
| S109 | `Authorized numbers` | `-1,0,1` | Números permitidos sin constante | Nombra el número con una constante |
| S5961 | `MaximumAssertionNumber` | 25 | Aserciones por test | Divide el test |
| S5843 | `maxComplexity` | 20 | Complejidad de una expresión regular | Simplifica o divide la regex |

Nombres (`format` en el XML): S100 métodos, S101 clases, S115 constantes, S117 variables locales, S3577 clases de test (`*Test`), S3578 métodos de test. El detalle de cada patrón está en el XML y en `profile.json`.

## Las 7 reglas propias de Bancolombia

Son reglas del repositorio `java` con parámetros `className`/`methodName`. Tipo y severidad vienen del XML.

| Clave | Tipo | Severidad | Prohibido | Alternativa |
|---|---|---|---|---|
| `reactive_avoid_block` | Code smell | MAJOR | `Mono.block()` y `block(Duration)` | `map`, `flatMap`, `zip`, `then` |
| `reactive_avoid_block_last` | Code smell | MAJOR | `Flux.blockLast()` | `collectList()`, `reduce()` |
| `java_avoid_thread_sleep` | Code smell | MAJOR | `Thread.sleep()` | `Mono.delay(Duration)` o `delayElement` |
| `java_reactive_avoid_insecure_trust_manager_factory` | Vulnerabilidad | MAJOR | `InsecureTrustManagerFactory` | Truststore corporativo en la JVM |
| `java_avoid_nooph_hostname_verifier_usage` | Vulnerabilidad | MAJOR | `NoopHostnameVerifier` | Verificador por defecto |
| `java_avoid_trust_strategy_overriding` | Vulnerabilidad | MAJOR | Sobrescribir `TrustStrategy` | Trust manager de la plataforma |
| `java_avoid_x509_trust_manager` | Security hotspot | MAJOR | `X509TrustManager` propio con `checkServerTrusted` vacío | `TrustManagerFactory` con el `KeyStore` válido |

Por qué existen, en una línea cada una:

- **`block()` y `blockLast()`** detienen un hilo del event loop de Netty. Con pocos hilos, unas cuantas llamadas bloqueadas agotan el servicio.
- **`Thread.sleep()`** congela un hilo del sistema operativo. En flujos reactivos usa un retardo no bloqueante.
- **Las cuatro de TLS** desactivan la verificación de certificados y abren la puerta a ataques de intermediario (man-in-the-middle).

```java
// Mal: bloquea el hilo
User user = userService.getUserById(id).block();

// Bien: se mantiene la cadena reactiva
return userService.getUserById(id)
        .map(ResponseEntity::ok)
        .defaultIfEmpty(ResponseEntity.notFound().build());
```

Alternativas por regla:
- `Thread.sleep()`: `Mono.delay(Duration)` en flujos reactivos; `@Scheduled(fixedDelay = ...)` en tareas agendadas.
- TLS: `-Djavax.net.ssl.trustStore=<ruta>` en las opciones de la JVM, con la contraseña en una variable de entorno, y el `SslContextBuilder` estándar. Con Apache HttpComponents usa el verificador por defecto, `DefaultHostnameVerifier`.
- `X509TrustManager`: `TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm())` inicializado con un `KeyStore` válido.
## Qué comprueba el verificador offline
Lee [`profile.json`](profile.json), campo `forbidden`. Las reglas existen en el XML de esta carpeta; el verificador las aplica solo si siguen activas.
| Regla | Nivel | Qué busca |
|---|---|---|
| Las 7 propias de Bancolombia | ERROR | `.block(`, `.blockLast(`, `Thread.sleep(`, `InsecureTrustManagerFactory`, `NoopHostnameVerifier`, `TrustStrategy`, `X509TrustManager` (cualquier mención) |
| `DES_USAGE`, `TDES_USAGE`, `ECB_MODE`, S5547 | ERROR | `Cipher.getInstance("DES...")`, `"DESede"`, `".../ECB/..."`, `"AES"` sin modo, `"RC4"`, `"RC2"`, `"Blowfish"` |
| `WEAK_MESSAGE_DIGEST_MD5`, `WEAK_MESSAGE_DIGEST_SHA1` | ERROR | `getInstance("MD5")`, `getInstance("SHA-1")`, `DigestUtils.md5*`, `DigestUtils.sha1*` |
| `PERMISSIVE_CORS` | ERROR | `allowedOrigins("*")`, `allowedOriginPatterns("*")`, `addAllowedOrigin("*")`, `@CrossOrigin("*")` |
| S1181 | ERROR | `catch` de `Throwable` o `Error` |
| `SPRING_CSRF_PROTECTION_DISABLED`, `SQL_INJECTION`, `COMMAND_INJECTION`, S6418, S2245 | AVISO | CSRF desactivado, SQL concatenado en la llamada, `Runtime.exec` con argumento no literal, variables con `password`, `secret`, `token`... asignadas a un literal, `new Random()` y `Math.random()` |
No detecta `catch` vacíos, cierre de recursos (S2095), nulos (S2259), flujo de datos ni secretos fuera de `.java`. Detalle en [LIMITS.md](../../docs/LIMITS.md).
## Seguridad: lo que el perfil vigila

Tipo y severidad según el XML.

| Tema | Reglas | Tipo / severidad | Qué hacer |
|---|---|---|---|
| Secretos literales | S6418, S2068 | Security hotspot / BLOCKER | Ningún valor literal con `password`, `token`, `secret`, `api-key`, `credential`. Inyecta desde variables de entorno o un gestor de secretos. |
| Credenciales en conexión | S2115 | Vulnerabilidad / BLOCKER | No pongas contraseñas en cadenas de conexión ni comandos |
| Inyección SQL | `SQL_INJECTION`, `SQL_PREPARED_STATEMENT_GENERATED_FROM_NONCONSTANT_STRING` | Vulnerabilidad / BLOCKER | Parámetros posicionales o nombrados; nunca concatenes |
| Otras inyecciones | `COMMAND_INJECTION`, `LDAP_INJECTION`, `XPATH_INJECTION` | Vulnerabilidad / CRITICAL | Evita `Runtime.exec` con entrada externa; valida y parametriza |
| Criptografía | `DES_USAGE`, `TDES_USAGE`, `ECB_MODE`, `NULL_CIPHER`, `CIPHER_INTEGRITY`, S5542, S5547 | Vulnerabilidad / BLOCKER | `AES/GCM/NoPadding`, IV aleatorio con `SecureRandom`, hash SHA-256 o superior |
| Hash débil | `WEAK_MESSAGE_DIGEST_MD5`, `WEAK_MESSAGE_DIGEST_SHA1` | Vulnerabilidad / MAJOR | SHA-256, SHA-384 o SHA-512 |
| Aleatoriedad | S2245 | Security hotspot / CRITICAL | `SecureRandom` para tokens, claves e IV |
| CORS y CSRF | `PERMISSIVE_CORS`, `SPRING_CSRF_PROTECTION_DISABLED` | Vulnerabilidad / BLOCKER | Orígenes explícitos; CSRF solo se desactiva en APIs sin estado con token |
| Cookies | `HTTPONLY_COOKIE`, `INSECURE_COOKIE` | Vulnerabilidad / BLOCKER | `HttpOnly` y `Secure` |
| XML | S2755 | Vulnerabilidad / BLOCKER | Desactiva DTD y entidades externas en los parsers |

## Confiabilidad y mantenibilidad

| Regla | Tipo / severidad | Qué hacer |
|---|---|---|
| S2259 | Bug / MAJOR | No dereferencies nulos: valida, usa `Optional` o `Objects.requireNonNull` |
| S2095 | Bug / CRITICAL | `try-with-resources` para todo `AutoCloseable` |
| S2142 | Bug / CRITICAL | Al capturar `InterruptedException`, reinterrumpe el hilo con `Thread.currentThread().interrupt()` |
| S1181 | Code smell / CRITICAL | No captures `Throwable` ni `Error` |
| S1163 | Code smell / CRITICAL | No lances excepciones desde `finally` |
| S1186 | Code smell / CRITICAL | Sin métodos ni bloques `catch` vacíos: registra o relanza |
| `EXS_EXCEPTION_SOFTENING_NO_CONSTRAINTS` | Code smell / CRITICAL | Al envolver una excepción, pasa la causa original |
| S125 | Code smell / CRITICAL | Borra el código comentado; el historial está en Git |
| S1172 | Code smell / MAJOR | Sin parámetros sin usar |
| S1452 | Code smell / CRITICAL | Sin comodines genéricos en tipos de retorno públicos |
| S1192 | Code smell / CRITICAL | Literal repetido 3 o más veces: constante |
| `mutant.coverage` | Code smell / INFO | Umbral de mutación en 0 en el XML; la meta del equipo es más alta ([QUALITY-GATE.md](../../docs/QUALITY-GATE.md)) |

## Pruebas y cobertura

Cobertura de Java con JaCoCo: `./gradlew clean test jacocoMergedReport` genera `build/reports/jacocoMergedReport/jacocoMergedReport.xml`. Mutación con PITest: `build/reports/pitest/mutations.xml`. Sonar calcula la cobertura con líneas y ramas, así que 95 % de líneas con 70 % de ramas queda por debajo del 90 % que pide la meta. `verificar_umbrales.py --cobertura` usa la misma fórmula.

## Límites de este documento

El verificador estático cubre una fracción de las 607 reglas. Los hallazgos que dependen del análisis semántico o de los plugins `findsecbugs`, `findbugs` y `fb-contrib` solo los ve Sonar. Detalle en [LIMITS.md](../../docs/LIMITS.md).

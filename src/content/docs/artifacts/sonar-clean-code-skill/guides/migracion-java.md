---
title: Cómo migrar un servicio Java
description: Aplica PracticesIngSw a una migración Java con Gradle, Spring Boot y WebFlux.
sidebar:
  order: 2
---

Usa este flujo para prevenir hallazgos antes del pipeline y corregir los que SonarQube confirme.

## Antes de empezar

- Confirma que el proyecto usa Java, Gradle, Spring Boot y WebFlux.
- Revisa el perfil asignado al proyecto. El snapshot local `PracticesIngSw` tiene 607 reglas y fecha 2026-11-13.
- Ten presente que ese perfil figura como `DEPRECATED` y no tiene sucesor confirmado.

## Trabaja de forma preventiva

1. Lee `profiles/java-practicesingsw/reference.md` antes de diseñar el cambio.
2. Mantén cada método dentro de los umbrales del XML: 30 líneas, 4 parámetros, complejidad ciclomática 10 y cognitiva 15, entre otros.
3. Conserva la cadena reactiva. Usa `map`, `flatMap`, `zip`, `then`, `delayElement` o `Mono.delay` según el caso.
4. Escribe pruebas con `StepVerifier` y aserciones sobre el comportamiento.
5. Genera JaCoCo y ejecuta el chequeo offline.

```bash
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
./gradlew clean test jacocoMergedReport
python3 "$SKILL_DIR/scripts/verificar_umbrales.py" --raiz . --cobertura --detalle
```

`SKILL_DIR` usa la ruta de Kiro. Cámbiala si instalaste la skill en otra herramienta. El comando termina con código `0` solo si no hay errores y la cobertura general llega a `90 %`. Con `--detalle` imprime cada hallazgo.

La cobertura general se calcula con líneas y ramas. El comando falla si el valor combinado es menor a `90 %`, aunque las líneas por sí solas superen ese umbral.

## Evita bloqueos reactivos

No uses llamadas bloqueantes como `Mono.block()`, `Flux.blockLast()` o `Thread.sleep()`. Estas llamadas ocupan los hilos del event loop y reducen la capacidad del servicio.

Mantén el valor dentro del flujo:

```java
import java.util.function.Function;
import reactor.core.publisher.Mono;

public final class ConsultaEstado {

    private final Function<String, Mono<String>> gateway;

    public ConsultaEstado(Function<String, Mono<String>> gateway) {
        this.gateway = gateway;
    }

    public Mono<String> consultarEstado(String id) {
        return gateway.apply(id)
                .map(String::trim)
                .defaultIfEmpty("NO_DISPONIBLE");
    }
}
```

El método devuelve un `Mono` sin bloquear. Si el gateway no emite valor, el resultado es `NO_DISPONIBLE`. Necesitas `io.projectreactor:reactor-core` en las dependencias.

## Evita atajos de seguridad
Desde `0.2.0`, el verificador offline marca como ERROR:
- `allowedOrigins("*")` y las variantes de CORS con comodín;
- `catch (Throwable)` y `catch (Error)`;
- `Cipher.getInstance` con `DES`, `DESede`, `RC4`, `ECB` o `AES` sin modo, y `MessageDigest` con `MD5` o `SHA-1`.
Usa `AES/GCM/NoPadding` y SHA-256 o superior. También marca como AVISO el CSRF desactivado, el SQL concatenado en la llamada, los secretos literales y `new Random()`. Los AVISO son heurísticas: confírmalos en Sonar. Para tokens, claves y vectores de inicialización usa `SecureRandom`.
## Conserva TLS seguro

No uses `InsecureTrustManagerFactory`, `NoopHostnameVerifier`, una `TrustStrategy` permisiva ni un `X509TrustManager` vacío. Configura la CA o el truststore válido en la JVM y conserva la verificación del certificado y del nombre del host.

## Corrige los hallazgos confirmados

1. Ejecuta el verificador offline y corrige los errores que pueda detectar.
2. Publica el cambio por el flujo normal del equipo para que el pipeline lo analice.
3. Ejecuta `sonar-check.sh` para la rama o el PR ya analizado.
4. Corrige la causa. No bajes umbrales ni agregues `NOSONAR` para ocultarla.
5. Repite después de un nuevo análisis hasta llegar a cero issues y cero hotspots por revisar.

```bash
export SONARQUBE_URL="https://sonar.example.com"
"$HOME/.kiro/skills/pragma-sonar-clean-code/scripts/sonar-check.sh" my-project --pr 42
```

Reemplaza la URL por la de tu servidor y `my-project` por la clave de tu proyecto. El comando termina con `0` solo si el análisis del PR está limpio.

Un hotspot requiere revisión humana. La skill no lo marca como seguro por su cuenta.

## Si los resultados no coinciden

El verificador offline usa expresiones regulares y conteos aproximados. SonarQube es la autoridad. Consulta los [límites conocidos](../../reference/perfiles/) y verifica que la rama, la clave del proyecto y el perfil asignado sean los correctos.

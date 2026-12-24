---
title: How to migrate a Java service
description: Apply PracticesIngSw to a Java migration with Gradle, Spring Boot, and WebFlux.
sidebar:
  order: 2
---

Use this workflow to prevent findings before the pipeline and fix findings confirmed by SonarQube.

## Before you start

Confirm that the project uses Java, Gradle, Spring Boot, and WebFlux. The local `PracticesIngSw` snapshot contains 607 rules dated 2026-11-13. It is marked `DEPRECATED`, and no successor is confirmed.

## Work preventively

1. Read `profiles/java-practicesingsw/reference.md`.
2. Keep methods within the XML thresholds, including 30 lines, 4 parameters, cyclomatic complexity 10, and cognitive complexity 15.
3. Preserve reactive chains with `map`, `flatMap`, `zip`, `then`, `delayElement`, or `Mono.delay`.
4. Write behavior tests with assertions and `StepVerifier`.
5. Generate JaCoCo and run the offline verifier.

```bash
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
./gradlew clean test jacocoMergedReport
python3 "$SKILL_DIR/scripts/verificar_umbrales.py" --raiz . --cobertura --detalle
```

`SKILL_DIR` uses the Kiro path. Change it if you installed the skill in another tool. The command exits with `0` only when there are no errors and overall coverage reaches `90%`. With `--detalle` it prints every finding.

Coverage combines lines and branches. The check fails below `90%` overall even when line coverage exceeds that threshold.

## Avoid blocking APIs

Do not use `Mono.block()`, `Flux.blockLast()`, or `Thread.sleep()` in reactive code.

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

The method returns a `Mono` without blocking. When the gateway emits no value, the result is `NO_DISPONIBLE`. You need `io.projectreactor:reactor-core` in your dependencies.

## Avoid security shortcuts
Since `0.2.0`, the offline verifier reports these as ERROR:
- `allowedOrigins("*")` and the wildcard CORS variants;
- `catch (Throwable)` and `catch (Error)`;
- `Cipher.getInstance` with `DES`, `DESede`, `RC4`, `ECB`, or `AES` without a mode, and `MessageDigest` with `MD5` or `SHA-1`.
Use `AES/GCM/NoPadding` and SHA-256 or stronger. It also reports disabled CSRF, SQL concatenated in the call, literal secrets, and `new Random()` as WARNING. WARNING results are heuristics: confirm them in Sonar. Use `SecureRandom` for tokens, keys, and initialization vectors.
## Preserve secure TLS

Do not use `InsecureTrustManagerFactory`, `NoopHostnameVerifier`, a permissive `TrustStrategy`, or an empty `X509TrustManager`. Configure a valid JVM CA or truststore and keep certificate and host-name verification enabled.

## Fix confirmed findings

Run the offline check, publish through the team's normal workflow, wait for the pipeline analysis, then query the analyzed branch or PR:

```bash
export SONARQUBE_URL="https://sonar.example.com"
"$HOME/.kiro/skills/pragma-sonar-clean-code/scripts/sonar-check.sh" my-project --pr 42
```

Replace the URL with your server's and `my-project` with your project key. The command exits with `0` only when the PR analysis is clean.

Fix the cause instead of lowering thresholds or hiding the issue. A person must review each security hotspot. The skill never marks one safe automatically.

If offline and live results differ, SonarQube is authoritative. Read the [profile limits](../../reference/perfiles/) and verify the project key, branch, and assigned profile.

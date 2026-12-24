---
title: Inicio rápido
description: Instala la skill y ejecuta el primer chequeo offline y la primera consulta live.
sidebar:
  order: 2
---

## Requisitos

- Bash 3.2 o superior.
- Python 3 y `curl`.
- Git.
- Acceso a SonarQube y una credencial personal solo para la consulta live.

## 1. Instala la skill

La fuente oficial vive en `.claude/skills/pragma-sonar-clean-code` del Pragma Hub. Con un clon completo, ejecuta:

```bash
git clone https://github.com/somospragma/backend-architecture-design-site-docs
cd backend-architecture-design-site-docs/.claude/skills/pragma-sonar-clean-code
./scripts/install.sh --kiro
```

También puedes descargar solo la ruta necesaria mediante sparse checkout:

```bash
git clone --filter=blob:none --sparse https://github.com/somospragma/backend-architecture-design-site-docs
cd backend-architecture-design-site-docs
git sparse-checkout set .claude/skills/pragma-sonar-clean-code
cd .claude/skills/pragma-sonar-clean-code
./scripts/install.sh --kiro
```

Cambia `--kiro` por `--gemini`, `--gemini-cli`, `--claude` o `--copilot` según tu herramienta. `jhcaraba-pragma` mantiene esta fuente en el Hub.

## 2. Ejecuta el chequeo offline

Desde la raíz del artefacto, valida el ejemplo Java incluido:

```bash
python3 scripts/verificar_umbrales.py --raiz examples/java/bueno --detalle
```

Debes recibir código de salida `0` y el mensaje final `Resultado: sin errores estaticos (Sonar sigue siendo la fuente de verdad)`.

Prueba también el ejemplo Angular/TypeScript:

```bash
python3 scripts/verificar_umbrales.py --raiz examples/typescript/bueno --detalle
```

Para revisar tu proyecto, cambia `--raiz` por su ruta. Agrega `--cobertura` después de generar JaCoCo o `coverage/lcov.info`. El comando falla si la cobertura general combinada es menor a `90 %`, incluso cuando las líneas llegan a `90 %`.

## 3. Prepara la consulta live

Crea y guarda tu acceso siguiendo la [guía de manejo seguro](../guides/token-seguro/):

```bash
export SONARQUBE_URL="https://sonar.example.com"
scripts/setup-token.sh
scripts/setup-token.sh --status
```

El primer comando es interactivo y no muestra lo que escribes. No pongas la credencial en el comando.

## 4. Consulta SonarQube

Define la URL de tu servidor SonarQube, entra al repositorio que el pipeline ya analizó y ejecuta los scripts desde la ruta donde instalaste la skill. El ejemplo usa la ruta de Kiro:

```bash
export SONARQUBE_URL="https://sonar.example.com"
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
"$SKILL_DIR/scripts/sonar-check.sh"
"$SKILL_DIR/scripts/quality-gate.sh"
```

Reemplaza `https://sonar.example.com` por la URL de tu servidor, la misma de `sonar.host.url` en tu pipeline.

`sonar-check.sh` termina con código `0` solo si el gate está en `OK`, hay cero issues, hay cero hotspots por revisar y la cobertura aplicable cumple `90 %`. Sin acceso configurado termina con código `3` y deja claro que solo ejecutó el chequeo offline.

:::caution[¿Necesitas la VPN?]
Si aparece «No se pudo alcanzar SonarQube… conecta la VPN», el script terminó con código `4`: tu equipo no llega al servidor. Conecta la VPN o la red corporativa y repite el comando. Mientras tanto, el chequeo offline sigue disponible. Si el código es `5`, el certificado no es de confianza: configura `SONARQUBE_CA_BUNDLE` con el PEM de tu CA; no desactives TLS.
:::

## Siguientes pasos

- Sigue el flujo para [migrar Java y Spring WebFlux](../guides/migracion-java/).
- Sigue el flujo para [Angular y TypeScript](../guides/angular-typescript/).
- Revisa todos los comandos en la [referencia de la CLI](../reference/cli/).

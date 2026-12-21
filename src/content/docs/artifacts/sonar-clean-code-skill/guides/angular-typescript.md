---
title: Cómo revisar Angular y TypeScript
description: Aplica Sonar way - IngSW antes y después del análisis de una aplicación Angular o TypeScript.
sidebar:
  order: 3
---

El perfil `Sonar way - IngSW` del snapshot 2026-11-13 contiene 184 reglas TypeScript.

## Trabaja de forma preventiva

1. Lee `profiles/typescript-sonarway-ingsw/reference.md`.
2. Mantén las funciones en 35 líneas o menos, con un máximo de 7 parámetros.
3. Mantén la complejidad ciclomática en 10, la cognitiva en 15 y cada `switch` en 10 casos.
4. Usa `camelCase` para funciones y `PascalCase` para clases.
5. Evita `bypassSecurityTrust*`, `eval` y valores sensibles literales.
6. Escribe pruebas y genera `coverage/lcov.info`.

## Ejecuta el chequeo offline

Desde la raíz del artefacto puedes comprobar el ejemplo incluido:

```bash
python3 scripts/verificar_umbrales.py --raiz examples/typescript/bueno --detalle
```

En tu aplicación, usa la ruta instalada y agrega cobertura:

```bash
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
npm test -- --coverage
python3 "$SKILL_DIR/scripts/verificar_umbrales.py" --raiz . --cobertura --detalle
```

`SKILL_DIR` usa la ruta de Kiro; cámbiala si instalaste la skill en otra herramienta. El comando termina con `0` solo si no hay errores y la cobertura general llega a `90 %`.

El cálculo combina las líneas y ramas de lcov. Una cobertura de líneas de `90 %` no compensa una cobertura de ramas baja si el valor general queda por debajo de `90 %`.

## Consulta el análisis publicado

Después de que el pipeline analice la rama o el PR:

```bash
export SONARQUBE_URL="https://sonar.example.com"
"$HOME/.kiro/skills/pragma-sonar-clean-code/scripts/sonar-check.sh" my-angular-app --branch feature/change
```

Reemplaza la URL por la de tu servidor y los nombres de ejemplo por los de tu proyecto y tu rama.

Para un PR usa `--pr 42` en lugar de `--branch`. La consulta exige `new_coverage` para un PR. En una rama exige `coverage` y también `new_coverage` cuando SonarQube la entrega.

## Corrige sin ocultar

Corrige la fuente del hallazgo. No desactives reglas ni uses una API de sanitización permisiva para hacer desaparecer un aviso. Cada security hotspot requiere una revisión humana basada en el origen de los datos y el contexto de ejecución.

El chequeo offline cubre 15 de 184 reglas. Revisa la [referencia de perfiles](../../reference/perfiles/) antes de interpretar un código `0` como cumplimiento completo.

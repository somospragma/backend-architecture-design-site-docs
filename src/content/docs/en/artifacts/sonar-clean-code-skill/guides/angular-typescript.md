---
title: How to review Angular and TypeScript
description: Apply Sonar way - IngSW before and after an Angular or TypeScript analysis.
sidebar:
  order: 3
---

The `Sonar way - IngSW` snapshot dated 2026-11-13 contains 184 TypeScript rules.

## Work preventively

1. Read `profiles/typescript-sonarway-ingsw/reference.md`.
2. Keep functions at 35 lines or fewer and at no more than 7 parameters.
3. Keep cyclomatic complexity at 10, cognitive complexity at 15, and each `switch` at 10 cases.
4. Use `camelCase` for functions and `PascalCase` for classes.
5. Avoid `bypassSecurityTrust*`, `eval`, and literal sensitive values.
6. Write tests and generate `coverage/lcov.info`.

## Run the offline check

```bash
python3 scripts/verificar_umbrales.py --raiz examples/typescript/bueno --detalle
```

For your application, run:

```bash
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
npm test -- --coverage
python3 "$SKILL_DIR/scripts/verificar_umbrales.py" --raiz . --cobertura --detalle
```

`SKILL_DIR` uses the Kiro path; change it if you installed the skill in another tool. The command exits with `0` only when there are no errors and overall coverage reaches `90%`.

The lcov calculation combines lines and branches. Line coverage of `90%` cannot compensate for low branch coverage when the overall value is below `90%`.

## Query the published analysis

After the pipeline analyzes the branch or PR:

```bash
export SONARQUBE_URL="https://sonar.example.com"
"$HOME/.kiro/skills/pragma-sonar-clean-code/scripts/sonar-check.sh" my-angular-app --branch feature/change
```

Replace the URL with your server's and the example names with your project and branch.

Use `--pr 42` instead of `--branch` for a pull request. PR checks require `new_coverage`; branch checks require `coverage` and also `new_coverage` when available.

Fix the source of each finding. Do not disable rules or use permissive sanitization to silence a result. A person must review each security hotspot.

The offline verifier covers 15 of 184 rules. Read the [profile reference](../../reference/perfiles/) before interpreting exit code `0` as full compliance.

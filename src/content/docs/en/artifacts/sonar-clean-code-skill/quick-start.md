---
title: Quick start
description: Install the skill and run the first offline check and live query.
sidebar:
  order: 2
---

## Requirements

- Bash 3.2 or newer.
- Python 3, `curl`, and Git.
- SonarQube access and a personal credential only for live checks.

## 1. Install the skill

The official source lives at `.claude/skills/pragma-sonar-clean-code` in the Pragma Hub. With a full clone, run:

```bash
git clone https://github.com/somospragma/backend-architecture-design-site-docs
cd backend-architecture-design-site-docs/.claude/skills/pragma-sonar-clean-code
./scripts/install.sh --kiro
```

You can also download only the required path with sparse checkout:

```bash
git clone --filter=blob:none --sparse https://github.com/somospragma/backend-architecture-design-site-docs
cd backend-architecture-design-site-docs
git sparse-checkout set .claude/skills/pragma-sonar-clean-code
cd .claude/skills/pragma-sonar-clean-code
./scripts/install.sh --kiro
```

Replace `--kiro` with `--gemini`, `--gemini-cli`, `--claude`, or `--copilot` as needed. `jhcaraba-pragma` maintains this source in the Hub.

## 2. Run an offline check

From the artifact root, validate both bundled clean examples:

```bash
python3 scripts/verificar_umbrales.py --raiz examples/java/bueno --detalle
python3 scripts/verificar_umbrales.py --raiz examples/typescript/bueno --detalle
```

Each command must exit with `0` and explain that SonarQube remains the source of truth. For your project, change `--raiz` and add `--cobertura` after generating JaCoCo or `coverage/lcov.info`. The command fails when overall combined coverage is below `90%`, even if line coverage is at least `90%`.

## 3. Prepare live access

Follow the [secure credential guide](../guides/token-seguro/), then run:

```bash
export SONARQUBE_URL="https://sonar.example.com"
scripts/setup-token.sh
scripts/setup-token.sh --status
```

Replace `https://sonar.example.com` with the URL of your SonarQube server, the same one as `sonar.host.url` in your pipeline.

The first command is interactive and does not echo the entered value.

## 4. Query SonarQube

Enter the repository already analyzed by the pipeline and run the scripts from the path where you installed the skill. The example uses the Kiro path:

```bash
export SONARQUBE_URL="https://sonar.example.com"
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
"$SKILL_DIR/scripts/sonar-check.sh"
"$SKILL_DIR/scripts/quality-gate.sh"
```

`sonar-check.sh` exits with `0` only when the gate is `OK`, there are no issues or hotspots to review, and applicable overall coverage reaches `90%`. Without configured access it exits with `3` and clearly reports that only the offline check ran.

:::caution[Do you need the VPN?]
If you see "No se pudo alcanzar SonarQube… conecta la VPN" (the script messages are in Spanish), the script exited with code `4`: your machine cannot reach the server. Connect the VPN or corporate network and run the command again. The offline check keeps working meanwhile. Code `5` means the certificate is not trusted: set `SONARQUBE_CA_BUNDLE` to your CA's PEM file and never turn TLS verification off.
:::

## Next steps

- Follow the [Java migration guide](../guides/migracion-java/).
- Follow the [Angular and TypeScript guide](../guides/angular-typescript/).
- Read the complete [CLI reference](../reference/cli/).

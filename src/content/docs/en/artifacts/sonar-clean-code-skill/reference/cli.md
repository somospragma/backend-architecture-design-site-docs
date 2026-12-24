---
title: CLI reference
description: Commands, options, and exit codes for every public artifact script.
sidebar:
  order: 1
---

Run commands from `.claude/skills/pragma-sonar-clean-code` in the [Pragma Hub repository](https://github.com/somospragma/backend-architecture-design-site-docs) unless another path is shown. `jhcaraba-pragma` maintains this source.

## install.sh

```bash
scripts/install.sh --kiro --claude
scripts/install.sh --all --dry-run
scripts/install.sh --copilot --project /path/project
```

Options: `--kiro`, `--gemini`, `--gemini-cli`, `--claude`, `--copilot`, `--all`, `--project DIR`, `--dry-run`, `-h`, and `--help`. With no tool option it installs for Kiro. Exit codes: `0` on completion and `2` for invalid arguments, destinations, or secret checks.

## verificar_umbrales.py

```bash
python3 scripts/verificar_umbrales.py --raiz . --cobertura --detalle
```

| Option | Default | Purpose |
|---|---|---|
| `--raiz PATH` | current directory | Selects the project root. |
| `--perfil ID[,ID]` | extension detection | Forces profiles. |
| `--perfiles-dir DIR` | artifact `profiles/` | Selects another profile catalog. |
| `--xml FILE` | profile XML | Uses another XML with exactly one profile. |
| `--solo-main` | off | Skips tests. |
| `--excluir GLOB` | empty | Adds a repeatable Ant exclusion. |
| `--no-leer-exclusiones` | off | Ignores literal `sonar.exclusions`. |
| `--cobertura` | off | Reads JaCoCo or lcov and requires overall coverage. |
| `--detalle` | off | Prints each finding. |
| `--listar-no-verificables` | off | Lists rules outside offline coverage. |
| `--json FILE` | none | Writes a JSON report. |

Exit codes: `0` without errors; `1` with errors or low overall coverage; `2` for invalid use, profile, or input. Warnings do not affect the code.

## sonar-check.sh

Reads the latest live analysis. It needs `SONARQUBE_URL` set to the HTTPS URL of your server and your personal access.

```bash
scripts/sonar-check.sh
scripts/sonar-check.sh my-project --branch main --min-coverage 90 --max 50
scripts/sonar-check.sh my-project --pr 42
```

Options: positional `PROJECT_KEY`, `--branch BRANCH`, `--pr NUMBER`, `--min-coverage N`, `--max N`, `--raiz DIR`, `-h`, and `--help`. Defaults are the detected project and branch, coverage `SONAR_MIN_COVERAGE` or `90`, and `30` displayed items. Exit codes: `0` clean; `1` pending findings or offline errors; `2` usage, missing `SONARQUBE_URL`, network, authentication, or response error; `3` no credential and a clean offline fallback; `4` SonarQube unreachable (timeout, DNS, or refused connection): connect the VPN or corporate network; `5` TLS certificate failure: use `SONARQUBE_CA_BUNDLE`.

## quality-gate.sh

```bash
scripts/quality-gate.sh my-project --branch main
scripts/quality-gate.sh my-project --pr 42
scripts/quality-gate.sh --name "Quality Gates - Nuevos" --solo-condiciones
```

Options: positional `PROJECT_KEY`, `--branch BRANCH`, `--pr NUMBER`, `--name GATE`, `--solo-condiciones`, `-h`, and `--help`. Exit codes: `0` for `OK` or conditions only; `1` for a failed gate; `2` for an error; `3` without configured access; `4` SonarQube unreachable (timeout, DNS, or refused connection): connect the VPN or corporate network; `5` TLS certificate failure: use `SONARQUBE_CA_BUNDLE`.

## sync-profiles.sh

```bash
scripts/sync-profiles.sh --list
scripts/sync-profiles.sh --profile java-practicesingsw --project-key my-project
scripts/sync-profiles.sh --offline old.xml new.xml
scripts/sync-profiles.sh --apply --fecha AAAA-MM-DD
```

Options: `--profile ID`, `--project-key KEY`, `--apply`, `--fecha DATE`, `--offline OLD NEW`, `--list`, `-h`, and `--help`. Exit codes: `0` aligned; `1` differences; `2` error, including a network error (nothing is compared then); `3` no credential for live mode; `4` SonarQube unreachable (timeout, DNS, or refused connection): connect the VPN or corporate network; `5` TLS certificate failure: use `SONARQUBE_CA_BUNDLE`.

## profile-diff.py

```bash
python3 scripts/profile-diff.py list --json
python3 scripts/profile-diff.py diff old.xml new.xml --limite 20
python3 scripts/profile-diff.py refresh profiles/java-practicesingsw --fecha AAAA-MM-DD --apply
python3 scripts/profile-diff.py reindex --apply
```

Global `--perfiles-dir DIR` changes the catalog. `list` accepts `--json`; `diff` accepts `--json` and `--limite`; `refresh` accepts `--xml`, `--fecha`, and `--apply`; `reindex` accepts `--apply`. Exit codes: `0` without differences or after completion; `1` for differences or an unapplied proposal; `2` for usage or read errors.

## setup-token.sh

```bash
scripts/setup-token.sh --dry-run
scripts/setup-token.sh --store keychain
scripts/setup-token.sh --store file --no-validate
scripts/setup-token.sh --status
```

Options: `--store auto|keychain|file`, `--dry-run`, `--status`, `--no-validate`, `-h`, and `--help`. Exit codes: `0` successful; `1` when status finds a rejected value; `2` for usage, validation, or storage errors; `3` when status finds no configuration; `4` and `5` in `--status` mean the same as above.

## check-no-secrets.sh

```bash
scripts/check-no-secrets.sh
scripts/check-no-secrets.sh path-to-check
scripts/check-no-secrets.sh --staged
```

Exit codes: `0` without findings; `1` with findings; `2` for usage or path errors.

## Internal scripts and tests

`scripts/lib/common.sh`, `scripts/lib/perfiles.py`, and `scripts/lib/sonar_json.py` are internal support and are not a stable API. Run the complete test suite with:

```bash
env -u SONARQUBE_TOKEN tests/run-tests.sh
```

`tests/mock_sonar.py` provides a local HTTPS fake during tests and never calls the real server. The suite exits with `0` only when every case passes. No script accepts personal access through `--token`.
## Reachability pre-check and codes 4 and 5
Before every live query, `sonar-check.sh`, `quality-gate.sh`, `sync-profiles.sh`, and `setup-token.sh --status` call `<SONARQUBE_URL>/api/system/status` with a short limit (`SONARQUBE_PREFLIGHT_TIMEOUT`, `10` seconds by default). If it does not answer, the script prints "No se pudo alcanzar SonarQube en <URL>. Este servidor suele requerir VPN o red corporativa: conecta la VPN y vuelve a intentarlo." (the message is in Spanish) and exits with `4`. A certificate error exits with `5` and points to `SONARQUBE_CA_BUNDLE`; the script never suggests turning TLS verification off. HTTP `401` or `403` exits with `2` and asks you to check your token. With HTTP `200` the script continues.

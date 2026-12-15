---
title: Quality Gate reference
description: Known Quality Gates - Nuevos conditions and the stricter internal target.
sidebar:
  order: 3
---

The server Quality Gate and the Pragma Sonar Clean Code target are separate controls. Passing the gate does not prove that the internal target passes.

## Known Quality Gates - Nuevos conditions

The documentation snapshot dated 2026-11-13 recorded these historical conditions. They can change.

### New code

| Metric | Fails when |
|---|---|
| `new_coverage` | below `70%` |
| `new_sqale_debt_ratio` | above `25%` |
| `new_blocker_violations` | above `1` |
| `new_maintainability_rating` | worse than `A` |

### Overall code

| Metric | Fails when |
|---|---|
| `blocker_violations` | above `1` |
| `coverage` | below `70%` |
| `dc5_mutationAnalysis_mutations_coverage` | below `50%` |
| `security_rating` | worse than `C` |
| `sqale_index` | above `960` |

These conditions belong to the documentation snapshot dated 2026-11-13. Confirm the current configuration with the script before quoting them.

## Stricter internal target

| Indicator | Internal target |
|---|---|
| Code smells, bugs, and vulnerabilities | `0` |
| Security hotspots to review | `0` |
| Applicable overall or new-code coverage | From `90%` to `100%` |
| Quality Gate | `OK` |

The coverage target applies to `coverage` or `new_coverage`, not only `line_coverage`.

## Read live conditions

```bash
scripts/quality-gate.sh my-project --branch main
scripts/quality-gate.sh my-project --pr 42
scripts/quality-gate.sh --name "Quality Gates - Nuevos" --solo-condiciones
```

The script exits with `0` for `OK`, `1` for a failed gate, `2` for an error, and `3` without configured access. Run `scripts/sonar-check.sh` to apply zero findings and the `90%` overall coverage target as well.

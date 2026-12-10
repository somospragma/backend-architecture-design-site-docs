---
title: Referencia del Quality Gate
description: Condiciones conocidas de Quality Gates - Nuevos y la meta interna más estricta.
sidebar:
  order: 3
---

El Quality Gate del servidor y la meta de Pragma Sonar Clean Code son controles distintos. Aprobar el gate no demuestra que se cumpla la meta interna.

## Condiciones conocidas de Quality Gates - Nuevos

El snapshot documental del 2026-11-13 registró estas condiciones para el gate `Quality Gates - Nuevos`. Son una referencia histórica y pueden cambiar.

### Código nuevo

| Métrica | Falla cuando |
|---|---|
| `new_coverage` | menor a `70 %` |
| `new_sqale_debt_ratio` | mayor a `25 %` |
| `new_blocker_violations` | mayor a `1` |
| `new_maintainability_rating` | peor que `A` |

### Código completo

| Métrica | Falla cuando |
|---|---|
| `blocker_violations` | mayor a `1` |
| `coverage` | menor a `70 %` |
| `dc5_mutationAnalysis_mutations_coverage` | menor a `50 %` |
| `security_rating` | peor que `C` |
| `sqale_index` | mayor a `960` |

Estas condiciones pertenecen al snapshot documental del 2026-11-13. Confirma la configuración vigente con el script antes de citarlas.

## Meta interna de la skill

| Indicador | Meta interna |
|---|---|
| Code smells | `0` |
| Bugs | `0` |
| Vulnerabilidades | `0` |
| Security hotspots por revisar | `0` |
| Cobertura general o de código nuevo, según el alcance | Entre `90 %` y `100 %` |
| Quality Gate | `OK` |

La meta de cobertura se aplica a `coverage` o `new_coverage`, no solo a `line_coverage`. Por eso puede fallar aunque la cobertura de líneas sea igual o superior a `90 %`.

## Consulta las condiciones vivas

Usa tu acceso personal:

```bash
scripts/quality-gate.sh my-project --branch main
scripts/quality-gate.sh my-project --pr 42
scripts/quality-gate.sh --name "Quality Gates - Nuevos" --solo-condiciones
```

El script consulta el gate asignado, sus condiciones actuales y el estado del alcance. Termina con `0` cuando el gate está en `OK`, `1` cuando falla, `2` ante un error y `3` cuando no hay acceso configurado.

Para aplicar además la meta de cero hallazgos y cobertura general de `90 %`, ejecuta `scripts/sonar-check.sh`.

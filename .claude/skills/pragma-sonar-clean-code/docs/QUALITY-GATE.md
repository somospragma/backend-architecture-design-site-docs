# Quality Gate

Qué exige Sonar para dar por buena una rama o un PR, y qué exige este artefacto además. Hay dos cosas distintas:

- **El Quality Gate de Sonar** es el mínimo que decide el servidor. Aprobarlo no basta.
- **La meta del equipo** es más estricta y es la que persigue la skill: cero issues, cero hotspots y cobertura de 90 % a 100 %.

## Gate configurado en Sonar

Gate **Quality Gates - Nuevos**, marcado como DEFAULT. Condiciones leídas de una captura del owner (parcial) y completadas con la API.

### Código nuevo (todas las ramas y los PR)

| Condición | Falla cuando |
|---|---|
| Coverage | menor a 70 % |
| Maintainability Rating | peor que A |
| Blocker Issues | más de 1 |
| Technical Debt Ratio | mayor a 25 % |

### Código completo (solo ramas)

| Condición | Falla cuando |
|---|---|
| Blocker Issues | más de 1 |
| Coverage | menor a 70 % |
| Mutation Coverage | menor a 50 % |
| Security Rating | peor que C |
| Otras | **La captura estaba cortada. Confirma con la API** (ver la lectura de abajo) |

### Lectura con la API, 2026-11-13

El snapshot documentado del gate contiene estas nueve condiciones:

| Métrica (clave en la API) | Falla cuando |
|---|---|
| `new_coverage` | < 70 |
| `new_sqale_debt_ratio` | > 25 |
| `new_blocker_violations` | > 1 |
| `new_maintainability_rating` | > 1 (peor que A) |
| `blocker_violations` | > 1 |
| `coverage` | < 70 |
| `dc5_mutationAnalysis_mutations_coverage` | < 50 |
| `security_rating` | > 3 (peor que C) |
| `sqale_index` | > 960 |

Coincide con la captura y agrega una condición: `sqale_index` (deuda técnica, en minutos según la definición de la métrica) mayor a 960. Es la lectura de un solo proyecto en una fecha. Los gates se editan: **lee los tuyos con la API** antes de citarlos.

## Cómo leer las condiciones vivas

```bash
scripts/quality-gate.sh                         # proyecto y rama actuales
scripts/quality-gate.sh <PROJECT_KEY> --pr 42   # un PR
scripts/quality-gate.sh --name "<NOMBRE_GATE>" --solo-condiciones
```

Usa tres endpoints de la API de Sonar:

| Endpoint | Para qué |
|---|---|
| `api/qualitygates/get_by_project?project=<key>` | Qué gate tiene asignado el proyecto |
| `api/qualitygates/show?name=<gate>` | Sus condiciones |
| `api/qualitygates/project_status?projectKey=<key>&branch=<rama>` | Estado actual en una rama o `pullRequest=<n>` |

Códigos de salida: 0 gate OK, 1 gate fallido, 2 error, 3 sin token.

## Meta estricta del equipo

Estos valores los propone el owner del artefacto. Son más exigentes que el gate de Sonar a propósito: el gate tolera deuda que esta skill no quiere acumular.

| Indicador | Gate de Sonar | Meta del equipo | Por qué |
|---|---|---|---|
| Cobertura (líneas y ramas, fórmula de Sonar) | ≥ 70 % | **90 % a 100 %** | Pedido del owner. Sonar mezcla líneas y ramas, así que 95 % de líneas con 70 % de ramas queda bajo 90 % |
| Code smells | sin límite directo | **0** | Pedido del owner |
| Bugs | sin límite directo | **0** | Un bug abierto es un fallo conocido |
| Vulnerabilidades | sin límite directo | **0** | Idem |
| Security hotspots por revisar | sin condición en las listas leídas | **0** | Cada hotspot se revisa y se marca como seguro o se corrige |
| Issues bloqueantes | tolera 1 | **0** | Un bloqueante tolerado deja de verse |
| Ratings de mantenibilidad, fiabilidad y seguridad | A en código nuevo; seguridad hasta C en código completo | **A** | Consistente con cero issues |
| Mutation coverage | ≥ 50 % | **80 % o más** (sugerencia) | La cobertura mide ejecución, no verificación. Un 90 % con aserciones débiles pasa el gate sin proteger nada. Es una sugerencia, no una condición de Sonar: ajústala con tu equipo |

`scripts/sonar-check.sh` aplica la meta: sale con 1 si hay cualquier issue o hotspot por revisar, si el gate falla o si la cobertura queda bajo `--min-coverage` (90 por defecto, o la variable `SONAR_MIN_COVERAGE`).

## PR y ramas

- En un **PR**, Sonar evalúa el código nuevo: el gate usa las métricas `new_*`. La skill exige `new_coverage` ≥ 90.
- En la **rama**, Sonar evalúa el código completo. La skill exige `coverage` ≥ 90 y, si Sonar la reporta, también `new_coverage` ≥ 90.
- Sonar solo conoce lo que el pipeline ya analizó. Para ver tus cambios en Sonar hay que subirlos a la rama o al PR y esperar el análisis ([LIMITS.md](LIMITS.md)).

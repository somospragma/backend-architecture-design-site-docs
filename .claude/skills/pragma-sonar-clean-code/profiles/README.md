# Perfiles de Sonar

Cada subcarpeta de `profiles/` es un perfil de calidad de Sonar con su snapshot. Los scripts descubren los perfiles leyendo esta carpeta y `index.json`. Añadir un perfil no exige editar ningún script.

| Carpeta | Lenguaje en Sonar | Perfil en Sonar | Reglas | Snapshot |
|---|---|---|---|---|
| [`java-practicesingsw/`](java-practicesingsw/) | `java` | `PracticesIngSw` (figura DEPRECATED en la UI) | 607 | 2026-11-13 |
| [`typescript-sonarway-ingsw/`](typescript-sonarway-ingsw/) | `ts` | `Sonar way - IngSW` | 184 | 2026-11-13 |

Los números salen de contar las reglas de cada XML. La tabla ampliada, con fuente y política de revisión, está en [docs/PROFILES.md](../docs/PROFILES.md).

## Qué contiene cada perfil

| Archivo | Para qué sirve |
|---|---|
| `profile.json` | Metadatos: id, lenguaje y nombre en Sonar, XML, fecha del snapshot, número de reglas, huella SHA-256, umbrales extraídos, APIs prohibidas, cobertura objetivo y estado deprecated |
| `*.xml` | Export del perfil que hace `api/qualityprofiles/backup`. Fuente de verdad de los umbrales |
| `reference.md` | Guía legible: umbrales, reglas propias y seguridad, con tipo y severidad del XML |

## Campos de `profile.json`

| Campo | Qué hace |
|---|---|
| `id` | Identificador, igual al nombre de la carpeta |
| `sonarLanguage`, `sonarProfile` | Se envían a `api/qualityprofiles/backup` |
| `xml`, `snapshotDate`, `rulesCount`, `sha256` | Snapshot local. Los recalcula `profile-diff.py refresh` |
| `deprecated`, `deprecationNote`, `successor` | Estado del perfil. `successor` queda en `null` hasta que lo confirmes en Sonar |
| `sourceExtensions`, `excludeDirs`, `testPathMarkers`, `testFileSuffixes` | Qué archivos analiza el verificador y cuáles son pruebas |
| `analyzer` | `java`, `typescript`, `generic` (solo S103 y S104) o `none` |
| `forbidden` | APIs prohibidas: regla, expresión regular y mensaje. Se aplican solo si la regla está activa en el XML. Campos opcionales: `text: true` busca en el código sin comentarios pero con el contenido de los literales (por ejemplo `Cipher.getInstance("DES")`), y `level: "AVISO"` marca una heurística que no hace fallar el verificador |
| `coverage` | Meta, formato (`jacoco` o `lcov`), ruta del informe y comando |
| `thresholdParams` y `thresholds` | Qué parámetros del XML se documentan, y su valor actual |

## Mantenimiento

```bash
scripts/sync-profiles.sh                # compara con Sonar (necesita tu token)
python3 scripts/profile-diff.py list    # lista lo que se descubrió
python3 scripts/profile-diff.py reindex # regenera index.json
```

Para añadir otro lenguaje, copia [`_template/`](_template/) y sigue [docs/ADD-A-PROFILE.md](../docs/ADD-A-PROFILE.md).

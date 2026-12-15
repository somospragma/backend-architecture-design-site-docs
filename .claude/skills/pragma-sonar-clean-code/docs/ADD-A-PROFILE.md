# Añadir un lenguaje o un perfil

La skill es extensible: cada perfil vive en su propia carpeta de `profiles/` y los scripts los descubren solos. No se edita ningún script. Ejemplo completo con Python al final.

## Qué necesitas

- Tu token ([TOKEN.md](TOKEN.md)) para descargar el XML, o un XML exportado por alguien con acceso.
- El nombre exacto del perfil en Sonar y la clave del lenguaje (`java`, `ts`, `js`, `py`, `kotlin`, `cs`, `web`, `css`...). Las claves de lenguaje las lista `api/languages/list`.

## Pasos

1. **Copia la plantilla**

   ```bash
   cp -R profiles/_template profiles/<lenguaje>-<perfil>
   rm profiles/<lenguaje>-<perfil>/README.md
   ```

   Usa minúsculas y guiones: `python-sonarway-ingsw`.

2. **Descarga el XML** con tu token. Pasarlo por stdin evita que quede en `ps`:

   ```bash
   printf 'header = "Authorization: Bearer %s"\n' "$SONARQUBE_TOKEN" |
     curl -sS -K - -G "$SONARQUBE_URL/api/qualityprofiles/backup" \
       --data-urlencode "language=py" --data-urlencode "qualityProfile=Sonar way - IngSW" \
       -o profiles/<id>/<archivo>.xml
   head -c 200 profiles/<id>/<archivo>.xml
   ```

   Debe empezar con `<?xml` y `<profile>`. Si ves un error, revisa el nombre del perfil, la clave del lenguaje y tu token.

3. **Rellena `profile.json`**. Todo lo que dice `REEMPLAZA`:

   | Campo | Qué poner |
   |---|---|
   | `id` | Igual al nombre de la carpeta |
   | `sonarLanguage`, `sonarProfile` | Los mismos valores que usaste en el paso 2 |
   | `xml` | Nombre del archivo descargado |
   | `snapshotDate` | Fecha de hoy |
   | `sourceExtensions` | Extensiones que se analizan, por ejemplo `[".py"]` |
   | `excludeDirs` | Carpetas que no se analizan (`.venv`, `__pycache__`...) |
   | `testPathMarkers`, `testFileSuffixes` | Cómo reconocer pruebas, por ejemplo `["/tests/"]` y `["_test.py"]` |
   | `analyzer` | `none` (solo informa reglas), `generic` (S103 y S104) o un analizador propio |
   | `forbidden` | APIs prohibidas del perfil: `{"rule": "<clave>", "regex": "<expresión>", "message": "<texto>"}`, más `"text": true` si la expresión debe ver el contenido de los literales y `"level": "AVISO"` si es una heurística. Solo agrega reglas que existan en el XML y cuya clave hayas verificado |
   | `coverage` | `format` (`jacoco` o `lcov`), `report` (ruta relativa al proyecto) y `command` |
   | `thresholdParams` | Lista `{ "rule": "S138", "param": "max", "label": "..." }` de los parámetros del XML que quieres documentar |

4. **Recalcula lo derivado del XML**

   ```bash
   python3 scripts/profile-diff.py refresh profiles/<id> --fecha AAAA-MM-DD --apply
   python3 scripts/profile-diff.py reindex --apply
   ```

   Se llenan `rulesCount`, `sha256` y `thresholds`, y se actualiza `profiles/index.json`.

5. **Escribe `reference.md`** del perfil: tabla de umbrales (valores del XML), reglas propias de la organización y reglas de seguridad con su tipo y severidad. Copia la estructura de [`java-practicesingsw/reference.md`](../profiles/java-practicesingsw/reference.md).

6. **Verifica el descubrimiento**

   ```bash
   scripts/sync-profiles.sh --list
   python3 scripts/verificar_umbrales.py --raiz <un-proyecto-del-lenguaje> --perfil <id>
   ```

   El verificador debe listar tu perfil, imprimir los umbrales leídos del XML y reportar cuántas reglas no verifica.

7. **Actualiza la documentación**: la tabla de [PROFILES.md](PROFILES.md), el [README](../README.md) y el [CHANGELOG](../CHANGELOG.md).

8. **Prueba**: `tests/run-tests.sh` y `scripts/check-no-secrets.sh`.

## Si quieres que el verificador chequee reglas del lenguaje nuevo

Con `analyzer: "generic"` se verifican S103 (largo de línea) y S104 (largo de archivo) si el XML las activa. Para más, escribe un analizador en `scripts/verificar_umbrales.py`:

1. Define una función `umbrales_<lenguaje>(reglas)` que lea los parámetros con `reglas.entero(...)` y `reglas.texto(...)`. Devuelve `None` para una regla inactiva y el chequeo se omite solo.
2. Define `verificar_<lenguaje>(ruta, texto, u, perfil, reglas, inf, es_test)`.
3. Regístralo en el diccionario `ANALIZADORES` junto con el conjunto de reglas que cubre (para que el informe diga cuántas reglas quedan sin verificar).
4. Conserva un ejemplo limpio en `examples/<lenguaje>/`. Genera los casos negativos dentro del directorio temporal de `tests/run-tests.sh`; no publiques fuentes con infracciones deliberadas.

Los analizadores son aproximaciones con expresiones regulares y conteo de llaves. Si tu lenguaje se estructura por indentación (Python), un análisis fiable pide el módulo `ast`; hazlo y documenta sus límites.

## Ejemplo: Python

Supón que el perfil se llama `Sonar way - IngSW` para `py`:

1. `cp -R profiles/_template profiles/python-sonarway-ingsw && rm profiles/python-sonarway-ingsw/README.md`
2. Descarga con `language=py` y `qualityProfile=Sonar way - IngSW` como en el paso 2.
3. En `profile.json`: `"sonarLanguage": "py"`, `"sourceExtensions": [".py"]`, `"excludeDirs": [".venv", "__pycache__", ".git"]`, `"testPathMarkers": ["/tests/"]`, `"analyzer": "generic"`, `"coverage": {"min": 90, "max": 100, "format": "lcov", "report": "coverage.lcov", "command": "pytest --cov --cov-report=lcov"}`.
4. `refresh` y `reindex`.
5. `python3 scripts/verificar_umbrales.py --raiz . --perfil python-sonarway-ingsw`.

Cuando conviertas esto en un aporte al Pragma Hub, agrega `python` a `languages` de la ficha y la tecnología que corresponda.

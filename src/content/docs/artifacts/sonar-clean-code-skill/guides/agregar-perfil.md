---
title: Cómo agregar un perfil
description: Extiende la skill a otro lenguaje con la plantilla y sin cambiar los scripts existentes.
sidebar:
  order: 5
---

Cada perfil vive en una carpeta autónoma. Los scripts descubren todas las carpetas válidas y omiten `profiles/_template/`.

## 1. Copia la plantilla

```bash
cp -R profiles/_template profiles/python-sonarway-ingsw
```

Usa un identificador en minúsculas y con guiones.

## 2. Agrega los archivos del perfil

La carpeta final debe contener:

```text
profiles/python-sonarway-ingsw/
├── profile.json
├── Sonar_way_IngSW_py.xml
└── reference.md
```

Puedes conservar el `README.md` copiado durante la preparación, pero no sustituye `reference.md`.

## 3. Completa profile.json

Reemplaza todos los marcadores de la plantilla. Define como mínimo:

- `id`, igual al nombre de la carpeta;
- `sonarLanguage` y `sonarProfile` con los valores exactos del servidor;
- `xml`, `snapshotDate`, extensiones y exclusiones;
- cómo reconocer pruebas;
- `analyzer`, con `none` o `generic` para una incorporación sin código nuevo;
- formato, ruta, comando y rango de cobertura general;
- APIs prohibidas solo si la regla existe en el XML;
- parámetros del XML que quieras mostrar en `thresholdParams`.

No completes manualmente `rulesCount`, `sha256` ni `thresholds`.

## 4. Incorpora el XML autorizado

Exporta el Quality Profile desde SonarQube con tu acceso personal o recibe un XML por un canal aprobado. No pongas la credencial en la URL, el nombre del archivo, un argumento o el repositorio.

Comprueba un XML recibido sin red:

```bash
scripts/sync-profiles.sh --offline perfil-anterior.xml profiles/python-sonarway-ingsw/Sonar_way_IngSW_py.xml
```

## 5. Genera los datos derivados

```bash
python3 scripts/profile-diff.py refresh profiles/python-sonarway-ingsw --fecha AAAA-MM-DD --apply
python3 scripts/profile-diff.py reindex --apply
```

El primer comando calcula el conteo, la huella SHA-256 y los umbrales. El segundo agrega el perfil a `profiles/index.json`.

## 6. Escribe la referencia

Crea `reference.md` con el nombre exacto, lenguaje, fecha, cantidad de reglas, umbrales, reglas de seguridad, cobertura y límites del chequeo offline. No presentes el analizador `none` o `generic` como cobertura completa del perfil.

## 7. Prueba sin editar scripts

```bash
scripts/sync-profiles.sh --list
python3 scripts/verificar_umbrales.py --raiz /ruta/proyecto --perfil python-sonarway-ingsw
env -u SONARQUBE_TOKEN tests/run-tests.sh
```

El perfil debe aparecer en la lista y el verificador debe declarar cuántas reglas puede revisar. La extensión básica no requiere cambios en `sync-profiles.sh`, `profile-diff.py` ni `verificar_umbrales.py`.

Solo necesitas editar código si decides crear un analizador semántico específico. Esa ampliación es distinta de agregar un perfil y debe incluir ejemplos y pruebas propias.

## 8. Actualiza el catálogo

Actualiza la tabla de perfiles, el changelog, el README y los campos `languages` y `technologies` de la ficha del Hub cuando corresponda.

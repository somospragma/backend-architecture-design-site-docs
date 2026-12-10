---
title: Cómo actualizar los perfiles
description: Compara los snapshots con SonarQube y registra cada cambio de reglas o umbrales.
sidebar:
  order: 4
---

Los snapshots actuales tienen fecha 2026-11-13. Revísalos una vez al mes y también cuando cambien SonarQube, un Quality Profile, el perfil asignado o el Quality Gate.

## Ten presente el estado de Java

`PracticesIngSw` aparece como `DEPRECATED`. El sucesor es desconocido. No cambies el nombre del perfil ni declares un reemplazo hasta confirmarlo con el equipo responsable y con el perfil asignado al proyecto.

## 1. Compara sin escribir

Con tu acceso personal ya configurado:

```bash
scripts/sync-profiles.sh
```

Para un perfil y proyecto concretos:

```bash
scripts/sync-profiles.sh --profile java-practicesingsw --project-key my-project
```

El script descarga una copia temporal, compara reglas, parámetros, tipo y severidad, y termina con código `1` si encuentra diferencias. Sin `--apply` no modifica el snapshot.

Si ya tienes dos XML autorizados, compara sin red:

```bash
scripts/sync-profiles.sh --offline perfil-anterior.xml perfil-nuevo.xml
```

## 2. Revisa el diff

Confirma por qué cambió cada regla. Determina si afecta el verificador, las referencias o los ejemplos. `profile-diff.py` no compara los `impacts` del modo MQR, así que revísalos aparte en SonarQube cuando aplique.

## 3. Aplica el snapshot

```bash
scripts/sync-profiles.sh --apply --fecha AAAA-MM-DD
python3 scripts/profile-diff.py reindex --apply
```

Borra el respaldo `.bak` después de revisar; no lo publiques.

## 4. Sincroniza la documentación

Actualiza en el mismo cambio:

- `snapshotDate`, `rulesCount` y la huella en `profile.json`;
- `profiles/index.json`;
- la referencia legible del perfil;
- `CHANGELOG.md`;
- `lastReviewed` de la ficha del Hub;
- las páginas `hosted` que citen fecha, cantidades o umbrales.

## 5. Valida

```bash
env -u SONARQUBE_TOKEN tests/run-tests.sh
scripts/check-no-secrets.sh
```

Ejecuta las pruebas sin credenciales para confirmar que no dependen de una consulta live. Después, una persona con acceso puede ejecutar la comparación live de forma separada.

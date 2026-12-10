# Perfiles de Sonar: estado, mantenimiento y actualización

Los perfiles son la copia local de lo que Sonar exige. Si Sonar cambia y la copia no, la skill valida contra reglas viejas. Esta página dice cuáles hay, de cuándo son y cómo mantenerlos alineados.

## Perfiles incluidos

| Id | Lenguaje en Sonar | Perfil en Sonar | Reglas | Snapshot | Fuente |
|---|---|---|---|---|---|
| `java-practicesingsw` | `java` | `PracticesIngSw` | 607 | 2026-11-13 | `api/qualityprofiles/backup?language=java&qualityProfile=PracticesIngSw` |
| `typescript-sonarway-ingsw` | `ts` | `Sonar way - IngSW` | 184 | 2026-11-13 | `api/qualityprofiles/backup?language=ts&qualityProfile=Sonar+way+-+IngSW` |

Cómo leer la tabla:

- **Reglas** es el conteo de elementos `<rule>` de cada XML, no un número copiado de otra parte.
- **Snapshot** es la fecha en que este artefacto tomó o verificó el perfil. Los XML se copiaron de una skill ya instalada por el owner; la fecha original en que alguien los exportó de Sonar no se conoce. Por eso importa verificar con `sync-profiles.sh`.
- El XML es la fuente de verdad de los umbrales. `reference.md` y `profile.json` se derivan de él.

Verificación contra el servidor, 2026-11-13: `scripts/sync-profiles.sh` descargó ambos perfiles con el token personal del owner y los comparó con los snapshots. Resultado: 0 reglas agregadas, 0 quitadas, 0 cambios de parámetros y de severidad en los dos. El conteo de reglas activas del servidor (607 y 184) coincidió.

### Aviso: el perfil Java figura como DEPRECATED

El owner reportó que la interfaz de Sonar muestra `PracticesIngSw` (Java) como **DEPRECATED**. Esto significa que puede existir otro perfil que lo reemplace, o que el equipo de Sonar planee retirarlo. Este artefacto **no sabe cuál es el sucesor y no lo asume**.

La API de perfiles no expone un campo que confirme el estado `DEPRECATED` mostrado por la interfaz. El campo `activeDeprecatedRuleCount` cuenta reglas obsoletas activas dentro de un perfil, no el estado del perfil completo. No lo uses para inferir un sucesor.

Qué hacer:

1. Ejecuta `scripts/sync-profiles.sh --project-key <tu-proyecto>`. Dice qué perfil tiene asignado tu proyecto en cada lenguaje y avisa si difiere del que trae el artefacto.
2. Si aparece otro perfil, agrégalo con [ADD-A-PROFILE.md](ADD-A-PROFILE.md). Pregunta al equipo de arquitectura o de calidad cuál es el sucesor antes de marcarlo en `profile.json` (`successor`).
3. Mientras tanto, `profile.json` mantiene `"deprecated": true` y `"successor": null`.

## Política de revisión

Revisa los perfiles:

- **Cada mes**, aunque nada haya cambiado.
- **Cada vez que Sonar publique cambios**: nueva versión del servidor, reglas agregadas o retiradas, cambios de umbrales.
- **Cada vez que cambie el Quality Gate o el perfil asignado** a tus proyectos.
- Cuando `verificar_umbrales.py` y Sonar discrepen en un hallazgo que no esperabas.

## Procedimiento paso a paso

Necesitas tu token ([TOKEN.md](TOKEN.md)) y acceso a la red de Sonar.

1. **Compara** con el servidor, sin escribir nada:

   ```bash
   scripts/sync-profiles.sh
   ```

   Sale con 0 si todo coincide, 1 si hay diferencias. Imprime reglas agregadas, quitadas, cambios de parámetros y de severidad, y propone los cambios de `profile.json` y una línea para el CHANGELOG.

2. **Revisa** lo que cambió. Un umbral nuevo (por ejemplo S138 pasa de 30 a 40) cambia lo que la skill exige.

3. **Aplica** si estás de acuerdo:

   ```bash
   scripts/sync-profiles.sh --apply --fecha AAAA-MM-DD
   ```

   Reemplaza el XML (deja una copia `.bak` que no se versiona), recalcula `rulesCount`, `sha256`, `snapshotDate` y los umbrales de `profile.json`.

4. **Regenera el catálogo**:

   ```bash
   python3 scripts/profile-diff.py reindex --apply
   ```

5. **Actualiza la documentación**: la tabla de arriba (conteo y fecha), `profiles/<id>/reference.md` si cambiaron umbrales o reglas propias, y una entrada en [CHANGELOG.md](../CHANGELOG.md).

6. **Prueba**: `tests/run-tests.sh` y `scripts/check-no-secrets.sh`.

7. Commit con mensaje convencional, por ejemplo `chore(profiles): actualizar PracticesIngSw al 2026-12-10`.

### Sin red ni token

Si alguien te pasó un XML nuevo, compáralo localmente:

```bash
scripts/sync-profiles.sh --offline profiles/java-practicesingsw/PracticesIngSw.xml /ruta/nuevo.xml
```

## Fechas y huella

`profile.json` guarda `snapshotDate` y `sha256` del XML. Si alguien edita el XML a mano, la huella deja de coincidir y `profile-diff.py refresh` lo muestra como cambio.

## Autorización de los XML

Los XML son configuración corporativa del cliente. El owner del aporte confirmó expresamente que pueden incluirse en este repositorio. Conserva su procedencia, fecha y huella al publicarlos o actualizarlos.

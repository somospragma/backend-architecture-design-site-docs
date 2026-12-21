---
title: Referencia de perfiles
description: Perfiles incluidos, cantidades de reglas y alcance real del chequeo offline.
sidebar:
  order: 2
---

## Snapshots incluidos

| Id | Quality Profile | Lenguaje | Reglas | Snapshot | Estado |
|---|---|---|---:|---|---|
| `java-practicesingsw` | `PracticesIngSw` | Java | 607 | 2026-11-13 | Figura como `DEPRECATED`; sucesor desconocido |
| `typescript-sonarway-ingsw` | `Sonar way - IngSW` | TypeScript | 184 | 2026-11-13 | Sin aviso de deprecación registrado |

Las cantidades salen de los elementos `<rule>` de cada XML autorizado. `profile.json` conserva la fecha, la huella SHA-256, las extensiones, los umbrales y la configuración de cobertura.

## Cobertura estática parcial

| Perfil | Reglas con chequeo offline aproximado | Reglas que requieren SonarQube |
|---|---:|---:|
| Java | 42 de 607, `6,9 %` | 565 |
| TypeScript | 15 de 184, `8,2 %` | 169 |

El chequeo offline usa expresiones regulares y conteos de estructura. Puede encontrar APIs prohibidas, tamaños, nombres y algunos patrones de seguridad, pero no reproduce el AST, el flujo de datos ni los plugins del servidor.

## Por qué SonarQube es la autoridad

SonarQube aplica todas las reglas activas del perfil asignado, interpreta el lenguaje, recibe la cobertura del pipeline y registra la revisión de hotspots. Solo una consulta al análisis publicado puede confirmar:

- el total de issues abiertos;
- los security hotspots pendientes;
- el Quality Gate asignado;
- la cobertura general y la cobertura de código nuevo;
- el perfil que usa realmente el proyecto.

Un código `0` del verificador offline significa que no encontró errores dentro de su alcance. No significa que las 607 o 184 reglas estén cumplidas.

## Cobertura general

La meta es de `90 %` a `100 %` sobre la métrica general. Para JaCoCo y lcov, el verificador combina líneas y ramas. Para una rama live exige `coverage` y, cuando existe, `new_coverage`. Para un PR exige `new_coverage`.

El resultado debe fallar si la cobertura general queda bajo `90 %`, incluso si `line_coverage` llega o supera ese valor.

## Mantenimiento

Sigue [Cómo actualizar los perfiles](../../guides/actualizar-perfiles/) cada mes y ante cambios del servidor, del perfil o del gate. No asumas el reemplazo de `PracticesIngSw`; confírmalo primero.

---
title: Introducción
description: Qué resuelve Pragma Sonar Clean Code, para quién es y cuáles son sus límites.
sidebar:
  order: 1
---

Pragma Sonar Clean Code guía a un agente de IA para prevenir y corregir hallazgos de SonarQube en proyectos Java y Angular/TypeScript.

La fuente oficial vive en la carpeta [`.claude/skills/pragma-sonar-clean-code`](https://github.com/somospragma/backend-architecture-design-site-docs/tree/main/.claude/skills/pragma-sonar-clean-code) del [repositorio del Pragma Hub](https://github.com/somospragma/backend-architecture-design-site-docs). `jhcaraba-pragma` es el owner responsable de mantenerla. Disponible desde `0.1.0`.

## Cuándo usarla

- Creas o migras servicios Java con Gradle, Spring Boot y WebFlux, o aplicaciones Angular/TypeScript.
- Mantienes los perfiles de calidad de SonarQube.
- Preparas un análisis antes de ejecutar el pipeline.

## Cuándo no

- Necesitas el veredicto de SonarQube sobre código que aún no se analizó. Publica el cambio, espera el pipeline y consulta con `sonar-check.sh`.
- Trabajas en un lenguaje sin perfil incluido. Agrégalo con la guía [Cómo agregar un perfil](./guides/agregar-perfil/).

## Qué objetivos aplica

| Indicador | Meta interna |
|---|---|
| Code smells, bugs y vulnerabilidades abiertos | `0` |
| Security hotspots por revisar | `0` |
| Quality Gate | `OK` |
| Cobertura general de SonarQube | Entre `90 %` y `100 %` |

La cobertura general combina líneas y ramas. Una cobertura de líneas igual o superior a `90 %` no cumple si el resultado general combinado queda por debajo de `90 %`.

## Cómo funciona

- El verificador offline lee los snapshots de los perfiles y detecta una parte de sus reglas antes de publicar código.
- La consulta live lee issues, hotspots, Quality Gate y cobertura del último análisis que SonarQube recibió.
- El flujo de actualización compara los XML locales con un perfil exportado y registra los cambios.
- La estructura `profiles/_template/` permite incorporar otros lenguajes sin cambiar los scripts para el descubrimiento y la validación básica.

## Límites

El chequeo offline es aproximado. Cubre 42 de las 607 reglas Java y 15 de las 184 reglas TypeScript del snapshot actual. No sustituye el análisis semántico de SonarQube.

La consulta live tampoco analiza archivos locales. Solo informa el último análisis disponible para la rama o el pull request solicitado. No prometas cero hallazgos hasta que SonarQube haya analizado esa versión del código.

El perfil Java `PracticesIngSw` figura como `DEPRECATED`. No se conoce un sucesor confirmado y la skill no lo inventa.

## Siguiente paso

Sigue el [inicio rápido](./quick-start/). Después consulta las [guías por tarea](./guides/migracion-java/) y la [referencia de la CLI](./reference/cli/).

---
title: Preguntas frecuentes
description: Respuestas sobre cobertura, perfiles, acceso, análisis offline y publicación.
sidebar:
  order: 90
---

## ¿El chequeo offline demuestra que cumplo todo el perfil?

No. Revisa aproximadamente 42 de 607 reglas Java y 15 de 184 reglas TypeScript. SonarQube es la autoridad para el perfil completo. Consulta la [referencia de perfiles](../reference/perfiles/).

## ¿Qué cobertura debe llegar a 90 %?

La cobertura general combinada que calcula SonarQube. Incluye líneas y ramas. El comando falla si esa métrica queda bajo `90 %`, aunque las líneas por sí solas lleguen a `90 %`.

## ¿Necesito acceso personal para el modo offline?

No. `verificar_umbrales.py`, `profile-diff.py diff` y `sync-profiles.sh --offline` no usan red ni credenciales.

## ¿Qué pasa si no configuro acceso para sonar-check.sh?

El script ejecuta el chequeo offline. Si ese chequeo queda limpio, termina con código `3` para impedir que se confunda con una validación live exitosa.

## ¿Puedo pasar el valor con --token?

No. Todos los scripts rechazan esa opción. Sigue la [guía de manejo seguro](../guides/token-seguro/).

## ¿La consulta live analiza mis cambios locales?

No. Lee el último análisis que SonarQube recibió para la rama o el PR. Publica por el flujo normal del equipo y espera el pipeline antes de consultar.

## ¿Qué hago con PracticesIngSw marcado como DEPRECATED?

Comprueba el perfil asignado con `scripts/sync-profiles.sh --project-key my-project`. No asumas un sucesor. Confírmalo con el equipo responsable antes de actualizar la documentación.

## ¿Puedo agregar Python, Kotlin u otro lenguaje?

Sí. Copia `profiles/_template/`, agrega `profile.json`, XML y `reference.md`, y regenera el índice. La incorporación básica no exige editar scripts. Sigue [Cómo agregar un perfil](../guides/agregar-perfil/).

## ¿El Quality Gate ya exige cero issues y 90 %?

No necesariamente. Las condiciones conocidas del gate son menos estrictas. La skill aplica una meta adicional de cero issues, cero hotspots por revisar y cobertura general entre `90 %` y `100 %`. Revisa la [referencia del Quality Gate](../reference/quality-gate/).

## ¿Qué URL uso en SONARQUBE_URL?

La URL HTTPS de tu servidor SonarQube, la misma de `sonar.host.url` en tu pipeline. La skill no trae ninguna por defecto porque ese host es interno de cada organización. Por ejemplo: `export SONARQUBE_URL="https://sonar.example.com"`.

## ¿Los XML corporativos están autorizados?

Sí. El owner confirmó que pueden incluirse en este aporte. La licencia confirmada para el repositorio es Apache-2.0 y el origen es `official`.

## ¿Dónde está el repositorio?

La fuente oficial está en `.claude/skills/pragma-sonar-clean-code` del repositorio público `https://github.com/somospragma/backend-architecture-design-site-docs`.

## ¿Quién mantiene el artefacto?

`jhcaraba-pragma` es el owner registrado en la ficha y responde por las actualizaciones del artefacto.
## ¿Qué significa el código 4 y qué hago?
SonarQube no respondió (timeout, DNS o conexión rechazada). Este servidor suele requerir VPN o red corporativa: conéctala y repite el comando. Entre tanto usa `verificar_umbrales.py`, que no necesita red. El código `5` indica un fallo del certificado TLS; configura `SONARQUBE_CA_BUNDLE` y nunca desactives la verificación.

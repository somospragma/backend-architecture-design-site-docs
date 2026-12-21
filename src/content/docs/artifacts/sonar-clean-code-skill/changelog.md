---
title: Cambios
description: Historial de Pragma Sonar Clean Code, con la versión más reciente primero.
sidebar:
  order: 99
---

## 0.2.0 — 2026-12-10
### Agregado
- El verificador offline comprueba algoritmos débiles, CORS con `"*"` y `catch (Throwable)`. Como heurísticas con nivel AVISO revisa CSRF desactivado, SQL concatenado, secretos literales y generadores no criptográficos.
- El chequeo offline cubre 42 de 607 reglas Java y 15 de 184 reglas TypeScript.
- La descripción de la skill indica cuándo activarla.
### Corregido
- Puedes repetir `tests/run-tests.sh` en una copia instalada que ya usaste.
- `sync-profiles.sh` termina con `2` cuando no puede consultar Sonar. Antes decía «hay diferencias».
- `--cobertura` imprime la fecha del informe y avisa si es anterior al código.

## 0.1.0 — 2026-11-13

### Agregado

- Skill para Java y Angular/TypeScript con meta de cero issues y cero hotspots por revisar.
- Snapshots `PracticesIngSw` de 607 reglas y `Sonar way - IngSW` de 184 reglas.
- Verificador offline, consultas live, lectura del Quality Gate y flujo seguro para el acceso personal.
- Meta de cobertura general combinada entre `90 %` y `100 %`.
- Plantilla extensible para perfiles de otros lenguajes.
- Documentación `hosted` en español e inglés.
- `SONARQUBE_URL` obligatoria para las consultas live: la skill no publica ningún host por defecto.
- Aclaración de que el chequeo offline cubre solo una parte de cada perfil.
- Aviso de que `PracticesIngSw` figura como `DEPRECATED` y no tiene sucesor confirmado.
- Aclaración de que las condiciones conocidas del Quality Gate son distintas de la meta interna más estricta.
- Autorización confirmada para incluir los XML corporativos en este aporte.

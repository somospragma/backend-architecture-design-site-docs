---
title: Changelog
description: Cambios de Clean Architecture Generator por versión.
sidebar:
  order: 99
---

Este changelog es del plugin. Las plantillas tienen sus propias versiones, en la [lista de tags del repositorio de templates](https://github.com/somospragma/backend-architecture-design-archetype-generator-templates/tags).

## 1.4.0 — 2026-12-23

### Agregado

- `generateUseCase` genera los métodos de `--methods`, con sus tipos: importa los agregados y value objects del dominio y, en reactivo, devuelve `Mono` o `Flux`. Un tipo que no existe en el proyecto sale como `Object`, con un aviso.
- `generateInputAdapter --type=rest` publica los endpoints de `--endpoints`, con sus parámetros y un record propio por cada petición y respuesta.
- **BIAN v14**, opcional. `listServiceDomains` busca entre sus 258 service domains y `showServiceDomain` muestra los agregados, operaciones y rutas de uno. `initCleanArch --serviceDomain`, con `--aggregates` y `--operations`, declara lo que el proyecto implementa, y `addServiceDomain` lo amplía. `generateEntity` ubica cada agregado en el contexto de su service domain. Lee la [guía](../guides/bian/).

### Cambiado

- Los casos de uso y endpoints sin implementar fallan con `UnsupportedOperationException` y 501. Antes respondían un resultado vacío que parecía correcto.
- Las rutas son las que escribes. Antes el adaptador publicaba siempre un CRUD en `/api/v1/<nombre>s`.
- Se rechazan endpoints repetidos, con dos cuerpos o con parámetros `PATH` que no están en la ruta.

### Al actualizar

- Lo ya generado no cambia. Los métodos, los endpoints y BIAN necesitan templates `v1.0.12` o posterior, que es lo que el plugin descarga por defecto. Si fijaste `templates.version` en `.cleanarch.yml`, súbelo a `v1.0.12`.
- Un proyecto que no usa BIAN no cambia.
- Si tu proyecto se creó con plantillas anteriores a `v1.0.10` y no arranca, lee [cómo arreglarlo](../faq/#por-qué-mi-proyecto-no-arranca-y-falla-con-el-formato-de-los-logs).

## 1.3.0 — 2026-12-22

### Agregado

- **Estándares opcionales.** `initCleanArch --standards` los incluye al crear el proyecto, `addStandard` agrega uno a un proyecto existente y `listStandards` muestra los disponibles. También se pueden declarar en la sección `standards` de `.cleanarch.yml` antes de crear el proyecto.
- **ISO 20022**, el primer estándar: value objects de negocio (`Money`, `Iban`, `Bic`...) y traductores de `pain.001` y `pacs.008`. Lee la [guía](../guides/iso-20022/).

### Al actualizar

- Los estándares necesitan templates `v1.0.9` o posterior, que es lo que el plugin descarga por defecto. Si fijaste `templates.version` en `.cleanarch.yml`, súbelo a `v1.0.9`.
- En un proyecto creado antes, ejecuta `validateStructure` después de `addStandard`. Regenera las pruebas de arquitectura; las anteriores no permiten que los adaptadores usen un estándar.
- Un proyecto que no activa estándares no cambia.

## 1.2.0 — 2026-12-15

### Agregado

- **DDD en el dominio.** `generateEntity` genera un agregado: la raíz con comportamiento y sin setters, su evento de creación y, la primera vez, el núcleo compartido (`AggregateRoot`, `DomainEvent`, `DomainException`). Vive en `domain.model.<contexto>.<agregado>` y queda declarado en la sección `domain` de `.cleanarch.yml`.
- `generateEntity --context` elige el contexto delimitado. Por defecto sale del nombre del proyecto (`payments-service` → `payments`).
- `generateValueObject` y `generateDomainEvent` generan value objects y eventos de dominio de un agregado o de un contexto.
- Los proyectos generados traen `DddRulesTest`, con las reglas DDD en ArchUnit.
- Los adaptadores de salida importan el agregado desde su paquete.

### Cambiado

- `generateEntity --hasId=false` se ignora: un agregado siempre tiene id.

### Corregido

- `generateEntity` usaba la plantilla reactiva también en proyectos imperativos.

### Al actualizar

- Necesita templates `v1.0.7` o posterior, que es lo que el plugin descarga por defecto. Si fijaste `templates.version` en `.cleanarch.yml`, súbelo a `v1.0.7`.
- Las entidades que ya existen en `domain.model` no cambian ni quedan bajo las reglas DDD; las nuevas salen como agregados.

## 1.1.2 — 2026-12-13

### Seguridad

- Las plantillas ya no pueden crear clases Java con `?new` ni usar `?api`. Antes una plantilla podía ejecutar comandos en la máquina que genera el proyecto, y las plantillas pueden venir de cualquier repositorio configurado en `.cleanarch.yml`. Ninguna plantilla oficial usa esos built-ins. Actualiza a esta versión.

### Cambiado

- Dependencias actualizadas: jackson-databind `2.23.0`, logback-classic `1.6.6` y OkHttp `4.12.1`.

## 1.1.1 — 2026-11-11

### Corregido

- El plugin genera con las plantillas de GitHub. Descarga el zip del tag una vez, lo guarda en `~/.cleanarch/templates-cache/archives/` y lo lee desde disco. La versión `1.1.0` buscaba los archivos fuera de la carpeta `templates/` y no podía listar los archivos de un adaptador, así que fallaba al crear el proyecto y al generar adaptadores.
- Un tag ya descargado se usa sin conexión si lo fijas con `templates.version`.

## 1.1.0 — 2026-11-11

No la uses: no puede generar con las plantillas de GitHub. Actualiza a `1.4.0`.

### Cambiado

- **Las plantillas salen del último tag `v1.x.y`**, no de la rama `main` del repositorio de templates. Una plantilla nueva o corregida llega con el siguiente tag, sin actualizar el plugin.
- El plugin rechaza plantillas de un `schemaVersion` que no entiende, con un mensaje que dice qué hacer.
- Dependencias actualizadas: FreeMarker `2.3.35`, jackson-databind `2.22.4`, logback-classic `1.5.38`, snakeyaml `2.7` y slf4j `2.0.20`.

### Agregado

- `templates.version` fija un tag de plantillas.
- `templates.branch` lee una rama de plantillas.

### Al actualizar desde 1.0.x

**Rompe compatibilidad:** el plugin `1.0.x` leía la rama `main` de templates, que ya no es compatible con él. Cambia la versión del plugin a `1.1.2` en `build.gradle.kts`.

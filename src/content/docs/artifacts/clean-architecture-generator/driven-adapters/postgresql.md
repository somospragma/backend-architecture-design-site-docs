---
title: PostgreSQL
description: El adaptador postgresql de generateOutputAdapter, con Spring Data R2DBC en reactivo y Spring Data JPA en imperativo.
sidebar:
  order: 4
---

Persiste una entidad en PostgreSQL. En reactivo usa Spring Data R2DBC; en imperativo, Spring Data JPA con Hibernate y un pool HikariCP. Úsalo para datos relacionales con transacciones.

## Cómo generarlo

```bash
./gradlew generateOutputAdapter --name=Order --entity=Order --type=postgresql
```

## Qué genera

| | Reactivo | Imperativo |
|---|---|---|
| Clases | `<Nombre>Adapter`, `<Nombre>Repository`, `config/<Nombre>R2dbcConfig`, `entity/<Entidad>Entity`, `mapper/<Entidad>EntityMapper` | `<Nombre>Adapter`, `<Nombre>Repository`, `config/<Nombre>JpaConfig`, `entity/<Entidad>Entity`, `mapper/<Entidad>EntityMapper` |
| Repositorio | `ReactiveCrudRepository<<Entidad>Entity, Long>` | `JpaRepository<<Entidad>Entity, Long>` |
| Paquete | `infrastructure.drivenadapters.<nombre>postgresql` | `infrastructure.drivenadapters.<nombre>postgresql` |

- El adaptador trae `save`, `findById`, `findAll` y `deleteById`. El `id` de la entidad de persistencia es `Long`.
- La entidad lleva `@Table` (y `@Entity` en imperativo). Para `--entity=Product`, la tabla es `products`.
- En reactivo, `<Nombre>R2dbcConfig` declara un `ConnectionFactoryInitializer`, con las líneas para ejecutar un `schema.sql` comentadas.
- En imperativo, `<Nombre>JpaConfig` crea el `DataSource` de Hikari, el `EntityManagerFactory` y el `PlatformTransactionManager`, y activa los repositorios JPA del paquete base.

## Dependencias

| Reactivo | Imperativo |
|---|---|
| `spring-boot-starter-data-r2dbc`, `r2dbc-postgresql` | `spring-boot-starter-data-jpa`, `postgresql`, `HikariCP` |

De prueba agrega `r2dbc-h2` en reactivo y `h2` en imperativo.

En reactivo, el adaptador agrega al `build.gradle.kts` una regla que fuerza una versión más nueva del cliente SCRAM, porque `r2dbc-postgresql` trae una con una vulnerabilidad conocida.

## Configuración

Desde templates `v1.0.6`, la URL, el usuario y la contraseña salen de variables de entorno: el archivo no trae credenciales. En reactivo, en un proyecto llamado `order-service`:

```yaml
spring:
  r2dbc:
    url: ${DB_URL:r2dbc:postgresql://localhost:5432/order-service}
    username: ${DB_USERNAME}
    password: ${DB_PASSWORD}
  data:
    r2dbc:
      repositories:
        enabled: true
```

En imperativo:

```yaml
spring:
  datasource:
    url: ${DB_URL:jdbc:postgresql://localhost:5432/order-service}
    username: ${DB_USERNAME}
    password: ${DB_PASSWORD}
    driver-class-name: org.postgresql.Driver
    hikari:
      maximum-pool-size: 10
      minimum-idle: 5
      connection-timeout: 30000
      idle-timeout: 600000
      max-lifetime: 1800000
      pool-name: order-serviceHikariPool
  jpa:
    hibernate:
      ddl-auto: ${DB_DDL_AUTO:validate}
    show-sql: false
```

| Variable | Obligatoria | Para qué |
|---|---|---|
| `DB_USERNAME` | Sí | Usuario de la base de datos. |
| `DB_PASSWORD` | Sí | Contraseña. Sin ella la aplicación no arranca. |
| `DB_URL` | No | URL de conexión. Por defecto, la base local con el nombre del proyecto. |
| `DB_DDL_AUTO` | No | Solo imperativo. Por defecto `validate`: Hibernate revisa que el esquema coincida y no lo cambia. |

## En local

Con una base vacía, deja que Hibernate cree las tablas solo en tu máquina:

```bash
DB_USERNAME=postgres DB_PASSWORD=postgres DB_DDL_AUTO=update ./gradlew bootRun
```

En los demás entornos deja `validate` y crea el esquema con migraciones (Flyway o Liquibase).

`<Nombre>JpaConfig` toma la URL, el usuario y la contraseña de `spring.datasource.*`, y `ddl-auto` y `show-sql` de `spring.jpa.*`. Ninguna configuración escribe en los logs las consultas ni los valores de sus parámetros.

## Sigue con

- [Adaptadores de salida](../overview/).
- [Cómo generar entidades, casos de uso y adaptadores](../../guides/generate-components/).

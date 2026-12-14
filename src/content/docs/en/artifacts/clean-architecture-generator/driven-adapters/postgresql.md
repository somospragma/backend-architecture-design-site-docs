---
title: PostgreSQL
description: The postgresql adapter of generateOutputAdapter, with Spring Data R2DBC in reactive and Spring Data JPA in imperative.
sidebar:
  order: 4
---

Persists an entity in PostgreSQL. In reactive it uses Spring Data R2DBC; in imperative, Spring Data JPA with Hibernate and a HikariCP pool. Use it for relational data with transactions.

## How to generate it

```bash
./gradlew generateOutputAdapter --name=Order --entity=Order --type=postgresql
```

## What it generates

| | Reactive | Imperative |
|---|---|---|
| Classes | `<Name>Adapter`, `<Name>Repository`, `config/<Name>R2dbcConfig`, `entity/<Entity>Entity`, `mapper/<Entity>EntityMapper` | `<Name>Adapter`, `<Name>Repository`, `config/<Name>JpaConfig`, `entity/<Entity>Entity`, `mapper/<Entity>EntityMapper` |
| Repository | `ReactiveCrudRepository<<Entity>Entity, Long>` | `JpaRepository<<Entity>Entity, Long>` |
| Package | `infrastructure.drivenadapters.<name>postgresql` | `infrastructure.drivenadapters.<name>postgresql` |

- The adapter comes with `save`, `findById`, `findAll` and `deleteById`. The persistence entity's `id` is a `Long`.
- The entity has `@Table` (and `@Entity` in imperative). For `--entity=Product`, the table is `products`.
- In reactive, `<Name>R2dbcConfig` declares a `ConnectionFactoryInitializer`, with the lines to run a `schema.sql` commented out.
- In imperative, `<Name>JpaConfig` creates the Hikari `DataSource`, the `EntityManagerFactory` and the `PlatformTransactionManager`, and enables the JPA repositories of the base package.

## Dependencies

| Reactive | Imperative |
|---|---|
| `spring-boot-starter-data-r2dbc`, `r2dbc-postgresql` | `spring-boot-starter-data-jpa`, `postgresql`, `HikariCP` |

For tests it adds `r2dbc-h2` in reactive and `h2` in imperative.

In reactive, the adapter adds a rule to `build.gradle.kts` that forces a newer SCRAM client, because `r2dbc-postgresql` brings one with a known vulnerability.

## Configuration

Since templates `v1.0.6`, the URL, user and password come from environment variables: the file holds no credentials. In reactive, in a project called `order-service`:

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

In imperative:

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

| Variable | Required | What for |
|---|---|---|
| `DB_USERNAME` | Yes | Database user. |
| `DB_PASSWORD` | Yes | Password. The application does not start without it. |
| `DB_URL` | No | Connection URL. Defaults to the local database named after the project. |
| `DB_DDL_AUTO` | No | Imperative only. Defaults to `validate`: Hibernate checks that the schema matches and never changes it. |

## Locally

With an empty database, let Hibernate create the tables on your machine only:

```bash
DB_USERNAME=postgres DB_PASSWORD=postgres DB_DDL_AUTO=update ./gradlew bootRun
```

Everywhere else keep `validate` and create the schema with migrations (Flyway or Liquibase).

`<Name>JpaConfig` takes the URL, user and password from `spring.datasource.*`, and `ddl-auto` and `show-sql` from `spring.jpa.*`. No setting writes the queries or their parameter values to the logs.

## Next

- [Driven adapters](../overview/).
- [How to generate entities, use cases and adapters](../../guides/generate-components/).

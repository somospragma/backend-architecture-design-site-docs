---
title: How to generate entities, use cases and adapters
description: The working order, the format of each option and how the plugin names what it generates.
sidebar:
  order: 4
---

With this guide you add to an existing project an entity, its use cases and the adapters that expose and persist them, in the order in which they depend on each other.

## Before you start

- `initCleanArch` created the project: the commands read the architecture, the paradigm and the package from `.cleanarch.yml`.
- Run the commands from the project root.

## The order

1. **Entity**: use cases and adapters use it.
2. **Use case**: input adapters call it.
3. **Output adapter**: creates the gateway the use case needs to persist or query.
4. **Input adapter**: exposes the use case.

## 1. Generate the entity

```bash
./gradlew generateEntity --name=Customer --fields="name:String,email:String,birthDate:LocalDate" --idType=UUID --context=customers
```

`generateEntity` generates a DDD aggregate:

- `--fields` is a comma-separated list of `field:Type`. The name goes in PascalCase and the fields in camelCase.
- The plugin adds an `id` field of the `--idType` type (`String`, `Long` or `UUID`; `String` by default). If you declare an `id` field, it ignores it.
- `--context` is the bounded context. If you leave it out, it uses the [BIAN service domain](../bian/) that has the aggregate, the only declared context or the project name without its suffix (`customer-service` → `customer`), in that order.
- `java.time` and `UUID` types are imported automatically.

You get, in the architecture's `model` package:

- `customers/customer/Customer.java`: the aggregate root. It has getters and no setters; state changes go in behavior methods that you write. `Customer.create(...)` creates a new one and registers the `CustomerCreated` event; the public constructor rebuilds one that comes from the database.
- `customers/customer/CustomerCreated.java`: the creation event.
- `shared/`: `AggregateRoot`, `DomainEvent` and `DomainException`, only the first time.

The aggregate is recorded in the `domain` section of `.cleanarch.yml`, and the output adapters you generate with `--entity=Customer` import it from its package.

### Value objects and events

Add the value objects and events the aggregate needs:

```bash
./gradlew generateValueObject --name=Email --fields=value:String --aggregate=Customer
./gradlew generateDomainEvent --name=CustomerEmailChanged --fields=customerId:String,email:String --aggregate=Customer
```

With `--context` instead of `--aggregate`, they go in the context's package so all its aggregates can use them. `DddRulesTest` checks that contexts and aggregates don't depend on each other, that aggregates have no public setters and that value objects and events are immutable.

## 2. Generate the use cases

```bash
./gradlew generateUseCase --name=RegisterCustomer \
  --methods="execute:Customer:customer:Customer|findById:Optional<Customer>:id:UUID|findAll:List<Customer>"
```

What it generates:

- In hexagonal, the `IRegisterCustomerUseCase` port in the ports package and the `RegisterCustomerUseCase` class that implements it. In onion, only the class.
- The methods in `--methods`, with their types imported. Each one fails with `UnsupportedOperationException` until you write its logic.
- You don't have to register it: `UseCasesConfig` registers as a bean every class in the use cases package whose name ends in `UseCase`, without putting Spring annotations in the domain.

`--methods` is required. Its format is `name:ReturnType[:param:Type…]`, with methods separated by `|`:

- Aggregates and value objects are looked up in the domain. If two contexts have the same type, write it with its package.
- A type the project doesn't have comes out as `Object`, with a warning. Create it first with `generateEntity` or `generateValueObject`.
- In reactive, `Customer` returns `Mono<Customer>`, `List<Customer>` returns `Flux<Customer>` and `void` returns `Mono<Void>`.

## 3. Generate the output adapter

```bash
./gradlew generateOutputAdapter --name=Customer --entity=Customer --type=postgresql
```

- `--type` is one of the [output adapters](../../driven-adapters/overview/). By default, `redis`.
- `--entity` is the entity it stores or queries.
- If it doesn't exist, it creates the `I<Entity>Gateway` gateway in the ports package, which the adapter implements and the use case uses.
- It creates a persistence entity and a MapStruct mapper between it and the domain entity, so the domain has no database annotations.

## 4. Generate the input adapter

```bash
./gradlew generateInputAdapter --name=Customer --type=rest --useCase=RegisterCustomer \
  --endpoints="/customers:POST:execute:Customer:customer:BODY:Customer"
```

The REST adapter publishes the routes you write, without a prefix. In imperative it is a `@RestController`; in reactive, a functional `Router` and `Handler`. Both receive the use case in the constructor. Each endpoint answers 501 until you implement it; read [what it generates](../../entry-points/rest/#what-it-generates).

`--endpoints` is required for `rest`. The format is:

```text
/path:METHOD:useCaseMethod:ReturnType[:param:SOURCE:Type…]
```

- `METHOD`: `GET`, `POST`, `PUT`, `DELETE` or `PATCH`.
- `SOURCE`: `PATH`, `BODY` or `QUERY`.
- The path starts with `/`. Separate endpoints with `|`.
- You can't repeat an endpoint, give it two bodies or declare a `PATH` parameter that isn't in the path.

The other types don't need `--endpoints`. `--useCase` is the use case they call, and `scheduled` can't be generated without it:

```bash
./gradlew generateInputAdapter --name=CustomerEvents --type=sqs-consumer --useCase=RegisterCustomer
./gradlew generateInputAdapter --name=CustomerCleanup --type=scheduled --useCase=RegisterCustomer
```

## How the plugin names what it generates

| What | Name | Example with `--name=Customer` |
|---|---|---|
| Adapter package | `--name` in lowercase + `--type` without hyphens | `infrastructure.drivenadapters.customerpostgresql` |
| Main class | `--name` + adapter suffix | `CustomerAdapter`, `CustomerHandler`, `CustomerController` |
| Secondary classes | `--name` + template name | `CustomerRepository`, `CustomerR2dbcConfig` |
| Module (only `hexagonal-multi-granular`) | `--name` in lowercase | `:customer` |

The classes each adapter generates are on its page, linked from the [entry points](../../entry-points/overview/) and [driven adapters](../../driven-adapters/overview/) overviews.

## What each adapter touches outside its folder

- **`build.gradle.kts`** of the module that contains it: its dependencies, Gradle plugins and test dependencies.
- **`application.yml`**: its properties, merged with the existing ones.
- **`settings.gradle.kts`**: only in `hexagonal-multi-granular`, to register the new module.

Before writing, the plugin backs up `application.yml` and `build.gradle.kts` to `.cleanarch/backups/`. If generation fails, it restores them.

## If something fails

- **`Adapter metadata not found for: X`**: that adapter type doesn't exist. Use one from the [input adapters](../../entry-points/overview/) or [output adapters](../../driven-adapters/overview/) tables.
- **`The following has evaluated to null or missing: useCaseType`**: `--useCase` is missing in a `scheduled` adapter.
- **`Endpoints are required`**: a `rest` adapter needs `--endpoints`.
- **`Not found in the domain, generated as Object`**: a type in `--methods` doesn't exist in the domain. It is a warning: create the type and change it in the use case and its port.
- **The build fails in the `architecture` tests**: some class breaks an architecture rule. The ArchUnit message says which class and which rule; read [what they check](../../reference/generated-project/#architecture-tests).

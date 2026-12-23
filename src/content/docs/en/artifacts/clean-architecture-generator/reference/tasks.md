---
title: Gradle tasks
description: Every plugin task, its options, default values and validations.
sidebar:
  order: 6
---

All tasks are in the `clean architecture` group (`./gradlew tasks --group "clean architecture"`). None of them asks questions: you pass everything with `--option=value` options. Boolean options are *flags*: you turn them on with `--option` and off with `--no-option`.

## initCleanArch

Creates the project in the current folder and writes `.cleanarch.yml`.

| Option | Required | Default | Values |
|---|---|---|---|
| `--package` | Yes | | Base package, for example `com.example.orders`. Each segment in lowercase, starting with a letter. |
| `--architecture` | No | `hexagonal-single` | `hexagonal-single`, `hexagonal-multi`, `hexagonal-multi-granular`, `onion-single` |
| `--paradigm` | No | `reactive` | `reactive`, `imperative` |
| `--framework` | No | `spring` | `spring` |
| `--standards` | No | | Optional standards separated by commas, for example `iso20022`. Since `1.3.0`. |
| `--serviceDomain` | No | | BIAN v14 service domain the project implements. Since `1.4.0`. |
| `--aggregates` | No | the control record | Aggregates of the service domain, separated by commas. Needs `--serviceDomain`. |
| `--operations` | No | all of each aggregate | Operations separated by commas: `Aggregate.Operation`, or just `Operation` with one aggregate. Needs `--serviceDomain`. |

- The project name is `rootProject.name` (or the folder name) and must match `[a-z][a-z0-9-]*`.
- The folder must be empty. Only `build.gradle(.kts)`, `settings.gradle(.kts)`, `gradlew`, `gradlew.bat`, `gradle/`, `.gradle/`, `build/`, `.git`, `.gitignore` and a `.cleanarch.yml` without a `project` section are allowed.
- It fails if `.cleanarch.yml` already has a project.
- The BIAN options are checked against the catalog before writing any file. Their rules are in the [BIAN guide](../../guides/bian/#declare-it-when-you-create-the-project).

```bash
gradle initCleanArch --package=com.example.orders --architecture=hexagonal-multi --paradigm=imperative
```

## listStandards

Available since `1.3.0`. Shows the optional standards the templates offer and marks the ones the project uses. It works before `initCleanArch`. DDD isn't listed because every project has it. Neither is BIAN, because it needs a service domain: choose it with `initCleanArch --serviceDomain` or `addServiceDomain`.

```bash
./gradlew listStandards
```

## addStandard

Available since `1.3.0`. Adds a standard to an existing project: its files, its dependencies and its entry in `.cleanarch.yml`.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | A name from `listStandards`, for example `iso20022`. |

```bash
./gradlew addStandard --name=iso20022
```

It doesn't overwrite: if one of the files already exists, it fails and changes nothing. In a project created with a plugin older than `1.3.0`, run `./gradlew validateStructure` afterwards.

## listServiceDomains

Available since `1.4.0`. Searches the 258 BIAN v14 service domains. It works before `initCleanArch`. The catalog comes with the templates (`v1.0.12` or later), so it doesn't call BIAN.

| Option | Required | Values |
|---|---|---|
| `--search` | No | Words, in English, to look for in the name, the description and the aggregates. All of them must match. Without it, it lists them all. |

```bash
./gradlew listServiceDomains --search=payment
```

## showServiceDomain

Available since `1.4.0`. Shows the aggregates of a service domain, their operations with the official route and the ISO 20022 types it uses. It works before `initCleanArch`.

| Option | Required | Values |
|---|---|---|
| `--name` | Yes | Service domain, ignoring case and spaces. If it doesn't exist, it fails and suggests the closest ones. |

```bash
./gradlew showServiceDomain --name=PaymentOrderInitiation
```

## addServiceDomain

Available since `1.4.0`. Adds a service domain to an existing project, or more aggregates and operations of one it already has. It only changes `.cleanarch.yml` and keeps what was declared.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | Service domain. |
| `--aggregates` | No | the control record | As in `initCleanArch`. |
| `--operations` | No | all of each aggregate | As in `initCleanArch`. |

```bash
./gradlew addServiceDomain --name=PaymentOrderInitiation --aggregates=Compliance
```

## generateEntity

Creates the root of a DDD aggregate and its creation event, and declares the aggregate in the `domain` section of `.cleanarch.yml`.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | PascalCase: `[A-Z][a-zA-Z0-9]*` |
| `--fields` | Yes | | `field:Type,field:Type`, in camelCase. The plugin adds the `id`. |
| `--context` | No | the aggregate's context if it already exists, the BIAN service domain that has it, the only declared context, or the project name without its suffix (`payments-service` → `payments`) | One lowercase word: `[a-z][a-z0-9]*`, other than `shared`. |
| `--idType` | No | `String` | `String` (a UUID as text), `UUID` or `Long`. With `String` and `UUID`, `create` generates the id; with `Long`, it receives it. |
| `--packageName` | No | the architecture's `model` package | Base package of the model; the context and the aggregate go under it. |
| `--hasId` | No | | Ignored since `1.2.0`: an aggregate always has an id. |

It generates, in the `model` package:

- `<context>/<aggregate>/<Name>.java`: the root. It has getters and behavior methods, no setters. `create(...)` registers the `<Name>Created` event, and the public constructor rebuilds one that already exists.
- `<context>/<aggregate>/<Name>Created.java`: the creation event, a record.
- `shared/AggregateRoot.java`, `shared/DomainEvent.java` and `shared/DomainException.java`, if missing.

An aggregate can only be in one context: if it already exists in another, the task fails.

```bash
./gradlew generateEntity --name=Order --fields="customerId:String,total:BigDecimal" --idType=UUID --context=sales
```

## generateValueObject

Available since `1.2.0`. Creates a value object: an immutable record that validates its values in the constructor.

| Option | Required | Values |
|---|---|---|
| `--name` | Yes | PascalCase. |
| `--fields` | Yes | `field:Type,field:Type`. |
| `--aggregate` | No | Puts it in that aggregate's package. |
| `--context` | No | Puts it in the context's package, shared by its aggregates. |

Without `--aggregate` or `--context`, it uses the only declared aggregate; if there are several, it fails and lists them. It also fails if the file already exists.

```bash
./gradlew generateValueObject --name=Money --fields=amount:BigDecimal,currency:String --aggregate=Order
```

## generateDomainEvent

Available since `1.2.0`. Creates a domain event: a record that implements `DomainEvent`, with its `occurredOn` instant. Name it in the past tense.

It has the same options as `generateValueObject`, but `--fields` is optional.

```bash
./gradlew generateDomainEvent --name=OrderPaid --fields=orderId:String,total:BigDecimal --aggregate=Order
```

## generateUseCase

Creates a use case and, in the hexagonal architectures, its input port. Each method fails with `UnsupportedOperationException` until you implement it.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | Name without the `UseCase` suffix: `CreateOrder` creates `CreateOrderUseCase`. |
| `--methods` | Yes | | `method:ReturnType[:param:Type…]`. Parameters separated by `:`, methods by `\|`. Domain types are imported; one that doesn't exist comes out as `Object`, with a warning. |
| `--generatePort` | No | on | `--no-generatePort` doesn't create the interface. Only for onion: in hexagonal the class implements the port and doesn't compile without it. |
| `--generateImpl` | No | on | `--no-generateImpl` doesn't create the class. You can't turn off both. |
| `--packageName` | No | the ports or use cases package | Must start with the base package. |

```bash
./gradlew generateUseCase --name=CreateOrder \
  --methods="execute:Order:order:Order|findById:Optional<Order>:id:UUID|findAll:List<Order>"
```

In reactive, `Order` returns `Mono<Order>`, `List<Order>` returns `Flux<Order>` and `void` returns `Mono<Void>`.

## generateOutputAdapter

Creates an output adapter, its gateway if missing, its persistence entity and its mapper.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | Adapter name, for example `Order`. |
| `--entity` | Yes | | Domain entity it stores or queries. |
| `--type` | No | `redis` | One of the [output adapters](../../driven-adapters/overview/). |
| `--methods` | No | | Validated with the `generateUseCase` format, but not used: the new gateway comes out empty. |
| `--packageName` | No | `<base package>.infrastructure.drivenadapters.<name><type>` | Full package. |

```bash
./gradlew generateOutputAdapter --name=Order --entity=Order --type=mongodb
```

## generateInputAdapter

Creates an input adapter that calls a use case.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | Adapter name, for example `Order`. |
| `--type` | No | `rest` | One of the [input adapters](../../entry-points/overview/). |
| `--useCase` | For `scheduled` | | Use case it calls, without the `UseCase` suffix. In `rest` it is optional, but without it nothing is injected. |
| `--endpoints` | Only for `rest` | | `/path:METHOD:method:ReturnType[:param:SOURCE:Type…]`, separated by `\|`. `METHOD`: `GET`, `POST`, `PUT`, `DELETE`, `PATCH`. `SOURCE`: `PATH`, `BODY`, `QUERY`. Read [what each endpoint generates](../../entry-points/rest/#what-it-generates). |
| `--packageName` | No | `<base package>.infrastructure.entrypoints.<name><type>` | Full package. |

```bash
./gradlew generateInputAdapter --name=Order --type=rest --useCase=CreateOrder \
  --endpoints="/orders:POST:execute:Order:order:BODY:Order|/orders/{id}:GET:findById:Order:id:PATH:UUID"
```

## listComponents

Lists the project's use cases and adapters. It has no options. It doesn't show aggregates: they are in the `domain` section of `.cleanarch.yml`.

In `hexagonal-multi-granular` and in `onion-single` the list can be incomplete, because it searches the `hexagonal-single` paths.

## validateStructure

Copies the architecture tests from the templates into the project and runs `./gradlew test --tests '*architecture*'`. Use it to bring in the rules of a new templates version. It has no options.

## validateTemplates

Checks that the templates are complete. It is for whoever maintains the templates.

| Option | Values |
|---|---|
| `--architecture` | Checks only that architecture. |
| `--adapter` | Checks only that adapter. |

Without options, it checks everything.

## updateTemplates

Deletes the templates cache and the memory of the latest tag, so the next generation queries GitHub again. In `developer` mode it does nothing. It has no options.

## clearTemplateCache

Deletes the templates cache in `~/.cleanarch/templates-cache/` and shows how much space it freed. It has no options.

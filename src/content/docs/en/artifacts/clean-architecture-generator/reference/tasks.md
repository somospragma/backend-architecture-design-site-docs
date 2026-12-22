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

- The project name is `rootProject.name` (or the folder name) and must match `[a-z][a-z0-9-]*`.
- The folder must be empty. Only `build.gradle(.kts)`, `settings.gradle(.kts)`, `gradlew`, `gradlew.bat`, `gradle/`, `.gradle/`, `build/`, `.git`, `.gitignore` and a `.cleanarch.yml` without a `project` section are allowed.
- It fails if `.cleanarch.yml` already has a project.

```bash
gradle initCleanArch --package=com.example.orders --architecture=hexagonal-multi --paradigm=imperative
```

## listStandards

Available since `1.3.0`. Shows the optional standards the templates offer and marks the ones the project uses. It works before `initCleanArch`. DDD isn't listed because every project has it.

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

## generateEntity

Creates the root of a DDD aggregate and its creation event, and declares the aggregate in the `domain` section of `.cleanarch.yml`.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | PascalCase: `[A-Z][a-zA-Z0-9]*` |
| `--fields` | Yes | | `field:Type,field:Type`, in camelCase. The plugin adds the `id`. |
| `--context` | No | the aggregate's context if it already exists, the only declared context, or the project name without its suffix (`payments-service` → `payments`) | One lowercase word: `[a-z][a-z0-9]*`, other than `shared`. |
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

Creates a use case and, in the hexagonal architectures, its input port. The `v1` templates generate a skeleton with `execute`, `findById`, `findAll`, `update` and `delete` on `Object` (`Mono`/`Flux` in reactive), with a `TODO` for your logic.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | Name without the `UseCase` suffix: `CreateOrder` creates `CreateOrderUseCase`. |
| `--methods` | Yes | | `method:ReturnType[:param:Type…]`. Parameters separated by `:`, methods by `\|`. It is validated, but the `v1` templates don't use it yet. |
| `--generatePort` | No | on | `--no-generatePort` doesn't create the interface. Only for onion: in hexagonal the class implements the port and doesn't compile without it. |
| `--generateImpl` | No | on | `--no-generateImpl` doesn't create the class. You can't turn off both. |
| `--packageName` | No | the ports or use cases package | Must start with the base package. |

```bash
./gradlew generateUseCase --name=CreateOrder --methods="execute:Order:order:Order"
```

## generateOutputAdapter

Creates an output adapter, its gateway if missing, its persistence entity and its mapper.

| Option | Required | Default | Values |
|---|---|---|---|
| `--name` | Yes | | Adapter name, for example `Order`. |
| `--entity` | Yes | | Domain entity it stores or queries. |
| `--type` | No | `redis` | One of the [output adapters](../../driven-adapters/overview/). |
| `--methods` | No | | Gateway methods, with the `generateUseCase` format. |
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
| `--useCase` | Yes, in practice | | Use case it calls, without the `UseCase` suffix. The templates use it even though the task doesn't validate it. |
| `--endpoints` | Only for `rest` | | `/path:METHOD:method:ReturnType[:param:SOURCE:Type…]`, separated by `\|`. `METHOD`: `GET`, `POST`, `PUT`, `DELETE`, `PATCH`. `SOURCE`: `PATH`, `BODY`, `QUERY`. It is validated, but the `v1` templates always publish a CRUD at `/api/v1/<name>s`. |
| `--packageName` | No | `<base package>.infrastructure.entrypoints.<name><type>` | Full package. |

```bash
./gradlew generateInputAdapter --name=Order --type=rest --useCase=CreateOrder \
  --endpoints="/orders:POST:execute:Order:order:BODY:Order"
```

## listComponents

Lists the project's entities, use cases and adapters. It has no options.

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

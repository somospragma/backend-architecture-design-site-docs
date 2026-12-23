---
title: REST
description: The rest adapter of generateInputAdapter, with Spring WebFlux in reactive and Spring MVC in imperative.
sidebar:
  order: 2
---

Exposes a use case as an HTTP API. In reactive it uses Spring WebFlux functional endpoints (`Router` and `Handler`); in imperative, a Spring MVC `@RestController` with OpenAPI annotations. Use it when another service or a frontend calls you over HTTP.

## How to generate it

```bash
./gradlew generateInputAdapter --name=Order --type=rest --useCase=CreateOrder \
  --endpoints="/orders:POST:execute:Order:order:BODY:Order|/orders/{id}:GET:findById:Order:id:PATH:UUID"
```

`--endpoints` is required. Since `1.4.0`, the adapter publishes exactly those routes, without a prefix. The format is in [the guide](../../guides/generate-components/#4-generate-the-input-adapter).

## What it generates

| | Reactive | Imperative |
|---|---|---|
| Classes | `<Name>Router`, `<Name>Handler`, `<Name>DTOMapper`, `<Name>WebFluxConfig` | `<Name>Controller`, `<Name>ExceptionHandler` |
| Routes | The ones in `--endpoints`, in the `Router` | The ones in `--endpoints`, in the `Controller` |
| Use case | Injected in the `Handler` constructor | Injected in the `Controller` constructor |
| Package | `infrastructure.entrypoints.<name>rest` | `infrastructure.entrypoints.<name>rest` |

- In reactive, `<Name>Router` is a `@Configuration` that declares the routes with `RouterFunctions`, and `<Name>Handler` is a `@Component` with one method per route.
- In imperative, `<Name>ExceptionHandler` is a `@RestControllerAdvice` that turns exceptions into error responses.
- Domain types aren't exposed. `Order` as a body becomes the `OrderRequest` record, and as a return type, `OrderResponse`. They sit inside the `Handler` or the `Controller`, without fields: you add them.
- `PATH` and `QUERY` parameters are converted to their type (`UUID`, `int`, `BigDecimal`, `LocalDate`…). Any other type is read as `String`. An invalid value answers 400.
- A path variable you don't declare is received as a `String`.
- Each endpoint answers 501 until you implement it; the `TODO` says which use case method to call.
- If two endpoints call the same method, they are told apart by the verb: `postExecute`, `putExecute`.

## Dependencies

| Reactive | Imperative |
|---|---|
| `spring-boot-starter-webflux` | `spring-boot-starter-web`, `spring-boot-starter-validation`, `springdoc-openapi-starter-webmvc-ui` |

For tests it adds `spring-boot-starter-test`, which the project already has.

## Configuration

In reactive, the adapter adds to `application.yml`:

```yaml
spring:
  reactor:
    context-propagation: auto
logging:
  level:
    com.example.orders.infrastructure.entrypoints.orderrest: DEBUG
    reactor.netty: INFO
```

In imperative:

```yaml
spring:
  web:
    resources:
      add-mappings: true
logging:
  level:
    com.example.orders.infrastructure.entrypoints.orderrest: DEBUG
    org.springframework.web.servlet: INFO
```

The template also brings `server.port`, the Actuator exposure and the `org.springframework.web` log level. The project already defines them, so they keep their values: port `8080` and Actuator with `health,info,prometheus`.

## Before production

- In reactive, `<Name>WebFluxConfig` opens CORS to any origin (`*`) on every route. Restrict the origins.
- Complete the request and response records, and call the use case in each method. None of them should still answer 501.

## Next

- [Entry points](../overview/).
- [How to generate entities, use cases and adapters](../../guides/generate-components/).

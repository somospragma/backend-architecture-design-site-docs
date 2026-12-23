---
title: REST
description: El adaptador rest de generateInputAdapter, con Spring WebFlux en reactivo y Spring MVC en imperativo.
sidebar:
  order: 2
---

Publica un caso de uso como API HTTP. En reactivo usa los endpoints funcionales de Spring WebFlux (`Router` y `Handler`); en imperativo, un `@RestController` de Spring MVC con anotaciones de OpenAPI. Úsalo cuando otro servicio o un frontend te llama por HTTP.

## Cómo generarlo

```bash
./gradlew generateInputAdapter --name=Order --type=rest --useCase=CreateOrder \
  --endpoints="/orders:POST:execute:Order:order:BODY:Order|/orders/{id}:GET:findById:Order:id:PATH:UUID"
```

`--endpoints` es obligatoria. Desde `1.4.0`, el adaptador publica exactamente esas rutas, sin prefijo. El formato está en [la guía](../../guides/generate-components/#4-genera-el-adaptador-de-entrada).

## Qué genera

| | Reactivo | Imperativo |
|---|---|---|
| Clases | `<Nombre>Router`, `<Nombre>Handler`, `<Nombre>DTOMapper`, `<Nombre>WebFluxConfig` | `<Nombre>Controller`, `<Nombre>ExceptionHandler` |
| Rutas | Las de `--endpoints`, en el `Router` | Las de `--endpoints`, en el `Controller` |
| Caso de uso | Se inyecta en el constructor del `Handler` | Se inyecta en el constructor del `Controller` |
| Paquete | `infrastructure.entrypoints.<nombre>rest` | `infrastructure.entrypoints.<nombre>rest` |

- En reactivo, `<Nombre>Router` es un `@Configuration` que declara las rutas con `RouterFunctions`, y `<Nombre>Handler` es un `@Component` con un método por ruta.
- En imperativo, `<Nombre>ExceptionHandler` es un `@RestControllerAdvice` que convierte las excepciones en respuestas de error.
- Los tipos del dominio no se exponen. `Order` como cuerpo sale como el record `OrderRequest`, y como retorno, `OrderResponse`. Quedan dentro del `Handler` o del `Controller`, sin campos: agrégalos tú.
- Los parámetros `PATH` y `QUERY` se convierten a su tipo (`UUID`, `int`, `BigDecimal`, `LocalDate`…). Otro tipo se lee como `String`. Un valor inválido responde 400.
- Una variable de la ruta que no declares se recibe como `String`.
- Cada endpoint responde 501 hasta que lo implementes; el `TODO` dice qué método del caso de uso llamar.
- Si dos endpoints llaman al mismo método, se distinguen por el verbo: `postExecute`, `putExecute`.

## Dependencias

| Reactivo | Imperativo |
|---|---|
| `spring-boot-starter-webflux` | `spring-boot-starter-web`, `spring-boot-starter-validation`, `springdoc-openapi-starter-webmvc-ui` |

De prueba agrega `spring-boot-starter-test`, que el proyecto ya trae.

## Configuración

En reactivo, el adaptador agrega a `application.yml`:

```yaml
spring:
  reactor:
    context-propagation: auto
logging:
  level:
    com.example.orders.infrastructure.entrypoints.orderrest: DEBUG
    reactor.netty: INFO
```

En imperativo:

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

La plantilla también trae `server.port`, la exposición de Actuator y el nivel de `org.springframework.web`. El proyecto ya los define, así que conservan sus valores: puerto `8080` y Actuator con `health,info,prometheus`.

## Antes de producción

- En reactivo, `<Nombre>WebFluxConfig` abre CORS a cualquier origen (`*`) en todas las rutas. Limita los orígenes.
- Completa los records de petición y respuesta, y llama al caso de uso en cada método. Ninguno debe seguir respondiendo 501.

## Sigue con

- [Adaptadores de entrada](../overview/).
- [Cómo generar entidades, casos de uso y adaptadores](../../guides/generate-components/).

---
title: Consumidor de Kafka
description: El adaptador kafka-consumer de generateInputAdapter, reactivo, con orden por partición, reintentos y dead letter topic.
sidebar:
  order: 6
---

Lee mensajes de un topic de Kafka con Spring for Apache Kafka y los procesa de forma reactiva. Úsalo cuando otro servicio publica eventos que tienes que procesar en orden y sin perder ninguno.

Solo existe en reactivo y necesita templates `v1.0.13` o posterior. No usa Reactor Kafka, que ya no se mantiene.

## Cómo generarlo

```bash
./gradlew generateInputAdapter --name=OrderEvents --type=kafka-consumer --useCase=ProcessOrder
```

## Qué genera

| | Reactivo |
|---|---|
| Clases | `<Nombre>KafkaConsumer` |
| Paquete | `infrastructure.entrypoints.<nombre>kafkaconsumer` |

- Tu lógica va en `process`, que recibe un mensaje y devuelve un `Mono<Void>`. No puede bloquear.
- No recibe el caso de uso: inyéctalo tú y llámalo desde `process`.
- Mientras no escribas `process`, cada mensaje va a la DLT. Así no se da por procesado algo que nadie procesó.

## Cómo procesa los mensajes

El `@KafkaListener` recibe un lote y devuelve un solo `Mono`:

- **Orden.** Los mensajes de una partición van uno tras otro, y las particiones, en paralelo. Con un `Mono` por mensaje se perdería el orden.
- **Confirmación.** El lote se confirma cuando termina el `Mono`. Hasta entonces no llegan más mensajes.
- **Reintentos.** Un mensaje que falla se reintenta con esperas crecientes, sin dejar pasar al siguiente de su partición.
- **DLT.** Cuando se agotan los intentos, el mensaje va a `dlt-topic` con el topic, la partición, el offset y el error en las cabeceras. `isRetryable` decide qué errores van directo, sin reintentar: por defecto, `IllegalArgumentException` y `UnsupportedOperationException`.

:::caution
No dejes que el `Mono` de `receive` termine en error. Spring Kafka lo escribe en el log y confirma el lote de todos modos, y esos mensajes se pierden. Por eso, si la DLT no está disponible, el consumidor insiste y se detiene hasta que pueda escribir en ella.
:::

## Dependencias

| Reactivo |
|---|
| `spring-boot-starter-kafka` |

De prueba agrega `spring-boot-starter-kafka-test`, que trae un broker en memoria (`@EmbeddedKafka`). El build también sube Snappy y LZ4, porque las versiones que trae el cliente de Kafka tienen vulnerabilidades conocidas.

## Configuración

Con `--name=OrderEvents`:

```yaml
spring:
  kafka:
    bootstrap-servers: localhost:9092
    consumer:
      auto-offset-reset: earliest
      max-poll-records: 100
kafka:
  consumers:
    orderevents:
      topic: orderevents
      group-id: orderevents-group
      dlt-topic: orderevents-dlt
      timeout: 30s
      retry:
        max-attempts: 3
        first-backoff: 1s
        max-backoff: 10s
```

- `topic` es el nombre del adaptador en minúsculas. Cámbialo por el de tu topic.
- `timeout` es lo máximo que dura un intento. Sin ese límite, un mensaje que no termina dejaría el consumidor parado sin que Kafka lo notara.
- `max-attempts` cuenta el primer intento.

## Antes de producción

- Crea el topic de la DLT junto con los demás. Si no existe y el broker no lo crea solo, el consumidor se detiene en el primer mensaje que no pueda procesar.
- Haz que `process` sea idempotente. Un reinicio o un rebalanceo entrega el lote otra vez.
- Un mensaje lento retrasa la confirmación de todo su lote. Si te pasa, baja `max-poll-records`.
- Vigila la DLT y decide quién revisa esos mensajes.

## Sigue con

- [Productor de Kafka](../../driven-adapters/kafka-producer/).
- [Adaptadores de entrada](../overview/).

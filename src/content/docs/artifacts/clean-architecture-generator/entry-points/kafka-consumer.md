---
title: Consumidor de Kafka
description: El adaptador kafka-consumer de generateInputAdapter, en los dos paradigmas, con orden por partición, reintentos y dead letter topic.
sidebar:
  order: 6
---

Lee mensajes de un topic de Kafka con Spring for Apache Kafka y los procesa en orden. Úsalo cuando otro servicio publica eventos que tienes que procesar sin perder ninguno.

Necesita templates `v1.0.13` o posterior en reactivo y `v1.0.18` o posterior en imperativo. No usa Reactor Kafka, que ya no se mantiene.

## Cómo generarlo

```bash
./gradlew generateInputAdapter --name=OrderEvents --type=kafka-consumer --useCase=ProcessOrder
```

## Qué genera

| | Reactivo | Imperativo |
|---|---|---|
| Clases | `<Nombre>KafkaConsumer` | `<Nombre>KafkaConsumer`, `config/<Nombre>KafkaConsumerConfig` |
| Paquete | `infrastructure.entrypoints.<nombre>kafkaconsumer` | `infrastructure.entrypoints.<nombre>kafkaconsumer` |

- Tu lógica va en `process`, que recibe un mensaje. En reactivo devuelve un `Mono<Void>` y no puede bloquear; en imperativo no devuelve nada.
- No recibe el caso de uso: inyéctalo tú y llámalo desde `process`.
- Mientras no escribas `process`, cada mensaje va a la DLT. Así no se da por procesado algo que nadie procesó.

## Cómo procesa los mensajes

Igual en los dos paradigmas:

- **Orden.** Los mensajes de una partición van uno tras otro, y las particiones, en paralelo.
- **Reintentos.** Un mensaje que falla se reintenta con esperas crecientes, sin dejar pasar al siguiente de su partición.
- **DLT.** Cuando se agotan los intentos, el mensaje va a `dlt-topic` con el topic, la partición, el offset y el error en las cabeceras. Los errores que un reintento no arregla van directo: por defecto, `IllegalArgumentException` y `UnsupportedOperationException`.
- **Sin pérdidas.** Si la DLT no está disponible, el mensaje no se confirma y el consumidor insiste hasta que pueda escribir en ella.

### En reactivo

El `@KafkaListener` recibe un lote y devuelve un solo `Mono`. El lote se confirma cuando termina, y hasta entonces no llegan más mensajes. Con un `Mono` por mensaje se perdería el orden. Para cambiar qué errores no se reintentan, usa `isRetryable`.

:::caution
No dejes que el `Mono` de `receive` termine en error. Spring Kafka lo escribe en el log y confirma el lote de todos modos, y esos mensajes se pierden.
:::

### En imperativo

El `@KafkaListener` recibe un mensaje cada vez y usa varios hilos: cada uno atiende sus particiones. De los reintentos y la DLT se encarga el `DefaultErrorHandler` de Spring Kafka, configurado en `<Nombre>KafkaConsumerConfig`. Para cambiar qué errores no se reintentan, usa `addNotRetryableExceptions` en esa clase.

:::caution
Deja salir las excepciones de `process`. Si capturas una y no la relanzas, Spring Kafka da el mensaje por procesado y no hay reintento ni DLT.

No declares un `DefaultErrorHandler` como bean. Spring Boot lo aplicaría también a los demás consumidores que no tengan el suyo.
:::

## Dependencias

| Reactivo | Imperativo |
|---|---|
| `spring-boot-starter-kafka` | La misma |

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
      timeout: 30s # solo en reactivo
      concurrency: 3 # solo en imperativo
      retry:
        max-attempts: 3
        first-backoff: 1s
        max-backoff: 10s
```

- `topic` es el nombre del adaptador en minúsculas. Cámbialo por el de tu topic.
- `timeout` es lo máximo que dura un intento en reactivo. Sin ese límite, un mensaje que no termina dejaría el consumidor parado sin que Kafka lo notara.
- `concurrency` es el número de hilos en imperativo. Los que superen las particiones del topic quedan sin trabajo.
- `max-attempts` cuenta el primer intento.

## Antes de producción

- Crea el topic de la DLT junto con los demás. Si no existe y el broker no lo crea solo, el consumidor se detiene en el primer mensaje que no pueda procesar.
- Haz que `process` sea idempotente. Un reinicio o un rebalanceo entrega mensajes otra vez.
- Si tus mensajes son lentos, baja `max-poll-records`. En reactivo, un mensaje lento retrasa la confirmación de todo su lote. En imperativo, si un lote tarda más de 5 minutos (`max.poll.interval.ms`), Kafka da el consumidor por caído y lo entrega otra vez.
- Vigila la DLT y decide quién revisa esos mensajes.

## Sigue con

- [Productor de Kafka](../../driven-adapters/kafka-producer/).
- [Adaptadores de entrada](../overview/).

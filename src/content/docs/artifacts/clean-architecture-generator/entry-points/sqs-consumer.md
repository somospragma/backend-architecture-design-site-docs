---
title: Consumidor de SQS
description: El adaptador sqs-consumer de generateInputAdapter, con Spring Cloud AWS SQS en los dos paradigmas.
sidebar:
  order: 5
---

Lee mensajes de una cola de Amazon SQS con `@SqsListener` de Spring Cloud AWS. En reactivo procesa cada mensaje con un `Mono`; en imperativo, de forma síncrona. Úsalo cuando otro servicio te avisa de algo de forma asíncrona.

## Cómo generarlo

```bash
./gradlew generateInputAdapter --name=OrderEvents --type=sqs-consumer --useCase=CreateOrder
```

## Qué genera

| | Reactivo | Imperativo |
|---|---|---|
| Clases | `<Nombre>SqsConsumer`, `config/<Nombre>SqsConsumerConfig` | `<Nombre>Consumer`, `config/<Nombre>SqsConsumerConfig` |
| Paquete | `infrastructure.entrypoints.<nombre>sqsconsumer` | `infrastructure.entrypoints.<nombre>sqsconsumer` |

- El consumidor lee la cola de `aws.sqs.consumer.queue-name`. Tu lógica va en `processMessage`.
- No recibe el caso de uso: inyéctalo tú y llámalo desde `processMessage`.
- `<Nombre>SqsConsumerConfig` crea el `SqsAsyncClient`, la fábrica de listeners con la concurrencia y el tiempo de espera de la configuración, y un `SqsTemplate`.

## Cuándo se borra un mensaje

El mensaje se borra de la cola solo cuando termina de procesarse bien. Si falla, SQS lo entrega otra vez cuando vence su tiempo de visibilidad. En reactivo pasa lo mismo si supera `timeout`.

En reactivo, `receiveMessage` devuelve un `CompletableFuture` que termina con tu `Mono`. No te suscribas al `Mono` ahí: el mensaje se borraría antes de procesarse.

## Dependencias

| Reactivo | Imperativo |
|---|---|
| `spring-cloud-aws-starter-sqs`, AWS SDK v2 `sqs` | Las mismas |

De prueba agrega Awaitility y, en reactivo, ElasticMQ, una cola en memoria que no necesita Docker. En imperativo agrega Testcontainers (`localstack` y `junit-jupiter`).

## Configuración

Con `--name=OrderEvents`:

```yaml
aws:
  sqs:
    consumer:
      region: us-east-1
      endpoint: null
      queue-name: orderevents-queue
      access-key: null
      secret-key: null
      max-concurrent-messages: 10
      poll-timeout: 10
      timeout: 20s # solo en reactivo
spring:
  cloud:
    aws:
      sqs:
        enabled: true
logging:
  level:
    io.awspring.cloud.sqs: DEBUG
    software.amazon.awssdk.services.sqs: DEBUG
```

- `queue-name` es `<nombre>-queue`. Cámbialo por el nombre de tu cola.
- `timeout` es lo máximo que dura el proceso de un mensaje en reactivo. Debe ser menor que el tiempo de visibilidad de la cola (30 segundos por defecto en SQS).
- Para desarrollo local, apunta `endpoint` a LocalStack (por ejemplo, `http://localhost:4566`).
- Las llaves solo se usan si pones las dos. En AWS, déjalas vacías y usa el rol de la aplicación.

## Antes de producción

- Configura una DLQ en la cola. Sin ella, un mensaje que siempre falla se reintenta hasta que vence su retención.
- Haz que `processMessage` sea idempotente. SQS puede entregar un mensaje más de una vez.
- En imperativo, la clase trae dos listeners sobre la misma cola: `receiveMessage`, con confirmación automática, y `receiveMessageWithManualAck`, con confirmación manual. Deja solo el que vas a usar.

## Si lo generaste con plantillas anteriores a `v1.0.15`

:::danger
El consumidor reactivo de esas plantillas pierde los mensajes que fallan: los borra de la cola antes de terminar de procesarlos. Corrígelo a mano, porque el generador no cambia el código que ya existe.
:::

1. Borra `receiveMessageWithManualAck`.
2. Cambia `receiveMessage` por este:

```java
@SqsListener("${aws.sqs.consumer.queue-name}")
public CompletableFuture<Void> receiveMessage(Message<String> message) {
    return Mono.defer(() -> processMessage(message))
            .subscribeOn(Schedulers.boundedElastic())
            .timeout(Duration.ofSeconds(20))
            .toFuture();
}
```

El consumidor imperativo no tiene este problema.

## Sigue con

- [Adaptadores de entrada](../overview/).
- [Cómo generar entidades, casos de uso y adaptadores](../../guides/generate-components/).

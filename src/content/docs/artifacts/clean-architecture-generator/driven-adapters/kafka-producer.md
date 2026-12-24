---
title: Productor de Kafka
description: El adaptador kafka-producer de generateOutputAdapter, que publica mensajes en Kafka de forma reactiva.
sidebar:
  order: 8
---

Publica mensajes en un topic de Kafka con el `KafkaTemplate` de Spring, dentro de un `Mono`. Úsalo para publicar eventos que otros servicios consumen. Para leerlos, usa el [consumidor de Kafka](../../entry-points/kafka-consumer/).

Solo existe en reactivo y necesita templates `v1.0.13` o posterior.

## Cómo generarlo

```bash
./gradlew generateOutputAdapter --name=OrderNotice --entity=Order --type=kafka-producer
```

## Qué genera

| | Reactivo |
|---|---|
| Clases | `<Nombre>KafkaProducer` |
| Paquete | `infrastructure.drivenadapters.<nombre>kafkaproducer` |

- `send(key, payload)` y `send(key, payload, headers)` devuelven un `Mono<RecordMetadata>`. El mensaje sale al suscribirte, y el `Mono` termina cuando el broker lo confirma.
- Implementa `I<Entidad>Gateway`. Agrega ahí el método que tu caso de uso necesita, impleméntalo convirtiendo el agregado a texto, por ejemplo JSON, y llama a `send`.
- No genera entidad de persistencia ni mapper.

## Orden

Los mensajes con la misma clave van a la misma partición. Para mantener su orden, envíalos uno tras otro, por ejemplo con `concatMap`. Con `flatMap` pueden salir en otro orden.

## Dependencias

| Reactivo |
|---|
| `spring-boot-starter-kafka` |

De prueba agrega `spring-boot-starter-kafka-test`, que trae un broker en memoria, y `reactor-test`. El build también sube Snappy y LZ4, porque las versiones que trae el cliente de Kafka tienen vulnerabilidades conocidas.

## Configuración

Con `--name=OrderNotice`:

```yaml
spring:
  kafka:
    bootstrap-servers: localhost:9092
    producer:
      acks: all
kafka:
  producers:
    ordernotice:
      topic: ordernotice
```

- `topic` es el nombre del adaptador en minúsculas. Cámbialo por el de tu topic.
- `acks: all` espera a que confirmen todas las réplicas sincronizadas.

## Sigue con

- [Consumidor de Kafka](../../entry-points/kafka-consumer/).
- [Adaptadores de salida](../overview/).

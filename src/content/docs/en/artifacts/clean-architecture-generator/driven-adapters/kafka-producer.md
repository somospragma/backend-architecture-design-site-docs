---
title: Kafka producer
description: The kafka-producer adapter of generateOutputAdapter, which publishes messages to Kafka in both paradigms.
sidebar:
  order: 8
---

Publishes messages to a Kafka topic with Spring's `KafkaTemplate` and waits for the broker to confirm them. Use it to publish events that other services consume. To read them, use the [Kafka consumer](../../entry-points/kafka-consumer/).

It needs templates `v1.0.13` or later in reactive and `v1.0.18` or later in imperative.

## How to generate it

```bash
./gradlew generateOutputAdapter --name=OrderNotice --entity=Order --type=kafka-producer
```

## What it generates

| | Reactive | Imperative |
|---|---|---|
| Classes | `<Name>KafkaProducer` | `<Name>KafkaProducer` |
| Package | `infrastructure.drivenadapters.<name>kafkaproducer` | `infrastructure.drivenadapters.<name>kafkaproducer` |

- `send(key, payload)` and `send(key, payload, headers)` publish a message:
  - In reactive they return a `Mono<RecordMetadata>`. The message goes out when you subscribe, and the `Mono` ends when the broker confirms it.
  - In imperative they return a `RecordMetadata` when the broker confirms. If it can't, they throw `KafkaException`.
- It implements `I<Entity>Gateway`. Add there the method your use case needs, implement it by converting the aggregate to text, for example JSON, and call `send`.
- It doesn't generate a persistence entity or a mapper.

## Order

Messages with the same key go to the same partition. To keep their order, send them one after the other. In reactive, do it with `concatMap`: with `flatMap` they can go out in a different order.

## Dependencies

| Reactive | Imperative |
|---|---|
| `spring-boot-starter-kafka` | The same |

For tests it adds `spring-boot-starter-kafka-test`, which brings an in-memory broker, and `reactor-test` in reactive. The build also upgrades Snappy and LZ4, because the versions the Kafka client brings have known vulnerabilities.

## Configuration

With `--name=OrderNotice`:

```yaml
spring:
  kafka:
    bootstrap-servers: localhost:9092
    producer:
      acks: all
      properties: # only in imperative
        max.block.ms: 10000
        request.timeout.ms: 10000
        delivery.timeout.ms: 30000
kafka:
  producers:
    ordernotice:
      topic: ordernotice
```

- `topic` is the adapter name in lowercase. Change it to your topic's name.
- `acks: all` waits for every in-sync replica to confirm.
- `max.block.ms` and `delivery.timeout.ms` limit how long `send` waits in imperative if the broker doesn't answer. Kafka's values are 60 and 120 seconds, too long for an HTTP request. They apply to every producer of the application.

## Next

- [Kafka consumer](../../entry-points/kafka-consumer/).
- [Driven adapters](../overview/).

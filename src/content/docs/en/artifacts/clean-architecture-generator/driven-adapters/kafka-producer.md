---
title: Kafka producer
description: The kafka-producer adapter of generateOutputAdapter, which publishes messages to Kafka reactively.
sidebar:
  order: 8
---

Publishes messages to a Kafka topic with Spring's `KafkaTemplate`, inside a `Mono`. Use it to publish events that other services consume. To read them, use the [Kafka consumer](../../entry-points/kafka-consumer/).

It only exists in reactive and needs templates `v1.0.13` or later.

## How to generate it

```bash
./gradlew generateOutputAdapter --name=OrderNotice --entity=Order --type=kafka-producer
```

## What it generates

| | Reactive |
|---|---|
| Classes | `<Name>KafkaProducer` |
| Package | `infrastructure.drivenadapters.<name>kafkaproducer` |

- `send(key, payload)` and `send(key, payload, headers)` return a `Mono<RecordMetadata>`. The message goes out when you subscribe, and the `Mono` ends when the broker confirms it.
- It implements `I<Entity>Gateway`. Add there the method your use case needs, implement it by converting the aggregate to text, for example JSON, and call `send`.
- It doesn't generate a persistence entity or a mapper.

## Order

Messages with the same key go to the same partition. To keep their order, send them one after the other, for example with `concatMap`. With `flatMap` they can go out in a different order.

## Dependencies

| Reactive |
|---|
| `spring-boot-starter-kafka` |

For tests it adds `spring-boot-starter-kafka-test`, which brings an in-memory broker, and `reactor-test`. The build also upgrades Snappy and LZ4, because the versions the Kafka client brings have known vulnerabilities.

## Configuration

With `--name=OrderNotice`:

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

- `topic` is the adapter name in lowercase. Change it to your topic's name.
- `acks: all` waits for every in-sync replica to confirm.

## Next

- [Kafka consumer](../../entry-points/kafka-consumer/).
- [Driven adapters](../overview/).

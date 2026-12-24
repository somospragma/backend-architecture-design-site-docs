---
title: Kafka consumer
description: The kafka-consumer adapter of generateInputAdapter, reactive, with order per partition, retries and a dead letter topic.
sidebar:
  order: 6
---

Reads messages from a Kafka topic with Spring for Apache Kafka and processes them reactively. Use it when another service publishes events that you have to process in order and without losing any.

It only exists in reactive and needs templates `v1.0.13` or later. It doesn't use Reactor Kafka, which is no longer maintained.

## How to generate it

```bash
./gradlew generateInputAdapter --name=OrderEvents --type=kafka-consumer --useCase=ProcessOrder
```

## What it generates

| | Reactive |
|---|---|
| Classes | `<Name>KafkaConsumer` |
| Package | `infrastructure.entrypoints.<name>kafkaconsumer` |

- Your logic goes in `process`, which receives a message and returns a `Mono<Void>`. It must not block.
- It doesn't receive the use case: inject it yourself and call it from `process`.
- Until you write `process`, every message goes to the DLT. That way nothing counts as processed when nobody processed it.

## How it processes messages

The `@KafkaListener` receives a batch and returns a single `Mono`:

- **Order.** Messages of a partition run one after the other, and partitions run in parallel. With one `Mono` per message, the order would be lost.
- **Commit.** The batch is committed when the `Mono` ends. No more messages arrive until then.
- **Retries.** A message that fails is retried with growing waits, without letting the next one of its partition pass.
- **DLT.** When the attempts run out, the message goes to `dlt-topic` with the topic, partition, offset and error in the headers. `isRetryable` decides which errors go straight there, without retries: by default, `IllegalArgumentException` and `UnsupportedOperationException`.

:::caution
Don't let the `Mono` of `receive` end with an error. Spring Kafka logs it and commits the batch anyway, and those messages are lost. That's why, if the DLT isn't available, the consumer keeps trying and stops until it can write to it.
:::

## Dependencies

| Reactive |
|---|
| `spring-boot-starter-kafka` |

For tests it adds `spring-boot-starter-kafka-test`, which brings an in-memory broker (`@EmbeddedKafka`). The build also upgrades Snappy and LZ4, because the versions the Kafka client brings have known vulnerabilities.

## Configuration

With `--name=OrderEvents`:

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

- `topic` is the adapter name in lowercase. Change it to your topic's name.
- `timeout` is the longest an attempt can take. Without that limit, a message that never ends would stop the consumer without Kafka noticing.
- `max-attempts` includes the first attempt.

## Before production

- Create the DLT topic along with the others. If it doesn't exist and the broker doesn't create it, the consumer stops at the first message it can't process.
- Make `process` idempotent. A restart or a rebalance delivers the batch again.
- A slow message delays the commit of its whole batch. If that happens to you, lower `max-poll-records`.
- Watch the DLT and decide who reviews those messages.

## Next

- [Kafka producer](../../driven-adapters/kafka-producer/).
- [Entry points](../overview/).

---
title: Kafka consumer
description: The kafka-consumer adapter of generateInputAdapter, in both paradigms, with order per partition, retries and a dead letter topic.
sidebar:
  order: 6
---

Reads messages from a Kafka topic with Spring for Apache Kafka and processes them in order. Use it when another service publishes events that you have to process without losing any.

It needs templates `v1.0.13` or later in reactive and `v1.0.18` or later in imperative. It doesn't use Reactor Kafka, which is no longer maintained.

## How to generate it

```bash
./gradlew generateInputAdapter --name=OrderEvents --type=kafka-consumer --useCase=ProcessOrder
```

## What it generates

| | Reactive | Imperative |
|---|---|---|
| Classes | `<Name>KafkaConsumer` | `<Name>KafkaConsumer`, `config/<Name>KafkaConsumerConfig` |
| Package | `infrastructure.entrypoints.<name>kafkaconsumer` | `infrastructure.entrypoints.<name>kafkaconsumer` |

- Your logic goes in `process`, which receives a message. In reactive it returns a `Mono<Void>` and must not block; in imperative it returns nothing.
- It doesn't receive the use case: inject it yourself and call it from `process`.
- Until you write `process`, every message goes to the DLT. That way nothing counts as processed when nobody processed it.

## How it processes messages

The same in both paradigms:

- **Order.** Messages of a partition run one after the other, and partitions run in parallel.
- **Retries.** A message that fails is retried with growing waits, without letting the next one of its partition pass.
- **DLT.** When the attempts run out, the message goes to `dlt-topic` with the topic, partition, offset and error in the headers. Errors that a retry can't fix go straight there: by default, `IllegalArgumentException` and `UnsupportedOperationException`.
- **No losses.** If the DLT isn't available, the message isn't committed and the consumer keeps trying until it can write to it.

### In reactive

The `@KafkaListener` receives a batch and returns a single `Mono`. The batch is committed when it ends, and no more messages arrive until then. With one `Mono` per message, the order would be lost. To change which errors aren't retried, use `isRetryable`.

:::caution
Don't let the `Mono` of `receive` end with an error. Spring Kafka logs it and commits the batch anyway, and those messages are lost.
:::

### In imperative

The `@KafkaListener` receives one message at a time and uses several threads: each one serves its partitions. Spring Kafka's `DefaultErrorHandler`, configured in `<Name>KafkaConsumerConfig`, takes care of the retries and the DLT. To change which errors aren't retried, use `addNotRetryableExceptions` in that class.

:::caution
Let the exceptions of `process` out. If you catch one and don't throw it again, Spring Kafka counts the message as processed and there's no retry or DLT.

Don't declare a `DefaultErrorHandler` as a bean. Spring Boot would also apply it to the other consumers that don't have their own.
:::

## Dependencies

| Reactive | Imperative |
|---|---|
| `spring-boot-starter-kafka` | The same |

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
      timeout: 30s # only in reactive
      concurrency: 3 # only in imperative
      retry:
        max-attempts: 3
        first-backoff: 1s
        max-backoff: 10s
```

- `topic` is the adapter name in lowercase. Change it to your topic's name.
- `timeout` is the longest an attempt can take in reactive. Without that limit, a message that never ends would stop the consumer without Kafka noticing.
- `concurrency` is the number of threads in imperative. Those beyond the partitions of the topic stay idle.
- `max-attempts` includes the first attempt.

## Before production

- Create the DLT topic along with the others. If it doesn't exist and the broker doesn't create it, the consumer stops at the first message it can't process.
- Make `process` idempotent. A restart or a rebalance delivers messages again.
- If your messages are slow, lower `max-poll-records`. In reactive, a slow message delays the commit of its whole batch. In imperative, if a batch takes longer than 5 minutes (`max.poll.interval.ms`), Kafka considers the consumer dead and delivers it again.
- Watch the DLT and decide who reviews those messages.

## Next

- [Kafka producer](../../driven-adapters/kafka-producer/).
- [Entry points](../overview/).

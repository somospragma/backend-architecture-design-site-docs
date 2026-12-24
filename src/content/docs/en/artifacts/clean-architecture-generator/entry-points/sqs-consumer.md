---
title: SQS consumer
description: The sqs-consumer adapter of generateInputAdapter, with Spring Cloud AWS SQS in both paradigms.
sidebar:
  order: 5
---

Reads messages from an Amazon SQS queue with Spring Cloud AWS `@SqsListener`. In reactive it processes each message with a `Mono`; in imperative, synchronously. Use it when another service notifies you of something asynchronously.

## How to generate it

```bash
./gradlew generateInputAdapter --name=OrderEvents --type=sqs-consumer --useCase=CreateOrder
```

## What it generates

| | Reactive | Imperative |
|---|---|---|
| Classes | `<Name>SqsConsumer`, `config/<Name>SqsConsumerConfig` | `<Name>Consumer`, `config/<Name>SqsConsumerConfig` |
| Package | `infrastructure.entrypoints.<name>sqsconsumer` | `infrastructure.entrypoints.<name>sqsconsumer` |

- The consumer reads the queue from `aws.sqs.consumer.queue-name`. Your logic goes in `processMessage`.
- It doesn't receive the use case: inject it yourself and call it from `processMessage`.
- `<Name>SqsConsumerConfig` creates the `SqsAsyncClient`, the listener factory with the configured concurrency and poll timeout, and an `SqsTemplate`.

## When a message is deleted

The message is deleted from the queue only when it is processed successfully. If it fails, SQS delivers it again when its visibility timeout ends. In reactive, the same happens if it exceeds `timeout`.

In reactive, `receiveMessage` returns a `CompletableFuture` that ends with your `Mono`. Don't subscribe to the `Mono` there: the message would be deleted before it is processed.

## Dependencies

| Reactive | Imperative |
|---|---|
| `spring-cloud-aws-starter-sqs`, AWS SDK v2 `sqs` | The same |

For tests it adds Awaitility and, in reactive, ElasticMQ, an in-memory queue that doesn't need Docker. In imperative it adds Testcontainers (`localstack` and `junit-jupiter`).

## Configuration

With `--name=OrderEvents`:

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
      timeout: 20s # only in reactive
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

- `queue-name` is `<name>-queue`. Change it to your queue's name.
- `timeout` is the longest a message can take to process in reactive. It must be shorter than the visibility timeout of the queue (30 seconds by default in SQS).
- For local development, point `endpoint` to LocalStack (for example, `http://localhost:4566`).
- The keys are only used if you set both. On AWS, leave them empty and use the application's role.

## Before production

- Set up a DLQ for the queue. Without it, a message that always fails is retried until its retention period ends.
- Make `processMessage` idempotent. SQS can deliver a message more than once.
- In imperative, the class comes with two listeners on the same queue: `receiveMessage`, with automatic acknowledgement, and `receiveMessageWithManualAck`, with manual acknowledgement. Keep only the one you'll use.

## If you generated it with templates older than `v1.0.15`

:::danger
The reactive consumer of those templates loses the messages that fail: it deletes them from the queue before it finishes processing them. Fix it by hand, because the generator doesn't change code that already exists.
:::

1. Delete `receiveMessageWithManualAck`.
2. Replace `receiveMessage` with this one:

```java
@SqsListener("${aws.sqs.consumer.queue-name}")
public CompletableFuture<Void> receiveMessage(Message<String> message) {
    return Mono.defer(() -> processMessage(message))
            .subscribeOn(Schedulers.boundedElastic())
            .timeout(Duration.ofSeconds(20))
            .toFuture();
}
```

The imperative consumer doesn't have this problem.

## Next

- [Entry points](../overview/).
- [How to generate entities, use cases and adapters](../../guides/generate-components/).

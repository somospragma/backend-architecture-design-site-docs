---
title: Productor de Kafka
description: El adaptador kafka-producer de generateOutputAdapter, que publica mensajes en Kafka en los dos paradigmas.
sidebar:
  order: 8
---

Publica mensajes en un topic de Kafka con el `KafkaTemplate` de Spring y espera a que el broker los confirme. Úsalo para publicar eventos que otros servicios consumen. Para leerlos, usa el [consumidor de Kafka](../../entry-points/kafka-consumer/).

Necesita templates `v1.0.13` o posterior en reactivo y `v1.0.18` o posterior en imperativo.

## Cómo generarlo

```bash
./gradlew generateOutputAdapter --name=OrderNotice --entity=Order --type=kafka-producer
```

## Qué genera

| | Reactivo | Imperativo |
|---|---|---|
| Clases | `<Nombre>KafkaProducer` | `<Nombre>KafkaProducer` |
| Paquete | `infrastructure.drivenadapters.<nombre>kafkaproducer` | `infrastructure.drivenadapters.<nombre>kafkaproducer` |

- `send(key, payload)` y `send(key, payload, headers)` publican un mensaje:
  - En reactivo devuelven un `Mono<RecordMetadata>`. El mensaje sale al suscribirte, y el `Mono` termina cuando el broker lo confirma.
  - En imperativo devuelven un `RecordMetadata` cuando el broker confirma. Si no puede, lanzan `KafkaException`.
- Implementa `I<Entidad>Gateway`. Agrega ahí el método que tu caso de uso necesita, impleméntalo convirtiendo el agregado a texto, por ejemplo JSON, y llama a `send`.
- No genera entidad de persistencia ni mapper.

## Orden

Los mensajes con la misma clave van a la misma partición. Para mantener su orden, envíalos uno tras otro. En reactivo, hazlo con `concatMap`: con `flatMap` pueden salir en otro orden.

## Dependencias

| Reactivo | Imperativo |
|---|---|
| `spring-boot-starter-kafka` | La misma |

De prueba agrega `spring-boot-starter-kafka-test`, que trae un broker en memoria, y `reactor-test` en reactivo. El build también sube Snappy y LZ4, porque las versiones que trae el cliente de Kafka tienen vulnerabilidades conocidas.

## Configuración

Con `--name=OrderNotice`:

```yaml
spring:
  kafka:
    bootstrap-servers: localhost:9092
    producer:
      acks: all
      properties: # solo en imperativo
        max.block.ms: 10000
        request.timeout.ms: 10000
        delivery.timeout.ms: 30000
kafka:
  producers:
    ordernotice:
      topic: ordernotice
```

- `topic` es el nombre del adaptador en minúsculas. Cámbialo por el de tu topic.
- `acks: all` espera a que confirmen todas las réplicas sincronizadas.
- `max.block.ms` y `delivery.timeout.ms` limitan cuánto espera `send` en imperativo si el broker no responde. Los valores de Kafka son 60 y 120 segundos, demasiado para una petición HTTP. Valen para todos los productores de la aplicación.

## Sigue con

- [Consumidor de Kafka](../../entry-points/kafka-consumer/).
- [Adaptadores de salida](../overview/).

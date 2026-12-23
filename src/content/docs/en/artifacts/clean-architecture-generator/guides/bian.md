---
title: How to use BIAN
description: Find the BIAN v14 service domain your microservice implements, declare it and generate its aggregates.
sidebar:
  order: 7
---

BIAN is an optional standard, available since version `1.4.0`. It divides a bank into 258 service domains and defines which operations each one offers. The plugin includes the BIAN v14 catalog so you can declare which one your microservice implements and name its aggregates the way BIAN does.

## What is optional and what isn't

- **DDD** always applies: with or without BIAN, `generateEntity` creates aggregates inside a bounded context.
- **BIAN** only comes in if you ask for it. Without `--serviceDomain`, the project has nothing from BIAN and you choose the names.
- **[ISO 20022](../iso-20022/)** is independent: you can use one, both or neither.

This is how BIAN translates to DDD:

| BIAN | In the project |
|---|---|
| Service domain | A bounded context, in `domain.model.<service domain in lowercase>`. |
| Control record (CR) | The main aggregate. |
| Behavior qualifier (BQ) | An additional aggregate. |
| Operation (`Initiate`, `Exchange`, `Retrieve`…) | A use case method, with its endpoint. |

## Find your service domain

Both commands work before `initCleanArch`, in a folder that only has the plugin in `build.gradle.kts`. BIAN is in English, so search in English:

```bash
gradle listServiceDomains --search=payment
```

See the aggregates and operations of one:

```bash
gradle showServiceDomain --name=PaymentOrderInitiation
```

The output, shortened:

```text
Aggregates (CR: control record, the main one; BQ: behavior qualifier):
  CR PaymentOrderInitiationTransaction
     - Initiate: Initiate a payment transaction
       POST /PaymentOrderInitiation/Initiate
     - Update: Update details of a payment transaction instruction
       PUT /PaymentOrderInitiation/{paymentorderinitiationid}/Update
  BQ OrderInitiation
     - Exchange: Verify or accept the payment transaction (results in a payment order)
       PUT /PaymentOrderInitiation/{paymentorderinitiationid}/OrderInitiation/{orderinitiationid}/Exchange
```

## Declare it when you create the project

```bash
gradle initCleanArch --package=com.example.payments \
  --serviceDomain=PaymentOrderInitiation \
  --aggregates=PaymentOrderInitiationTransaction,OrderInitiation \
  --operations=OrderInitiation.Exchange
```

This project implements every operation of `PaymentOrderInitiationTransaction` and only `Exchange` of `OrderInitiation`.

- Without `--aggregates`, it takes the ones `--operations` names. If there are none either, the control record.
- An aggregate with no operations in `--operations` takes all of them.
- An operation is written `Aggregate.Operation`. With a single aggregate, `Operation` is enough.
- `FiduciaryAgreement`, `InteractiveHelp` and `PartyAssetDirectory` have no control record: they need `--aggregates`.
- BIAN publishes no operations for 16 service domains, and those can't be used. `showServiceDomain` says so.
- A name that isn't in the catalog fails with the valid values, before writing any file.

If several microservices share an aggregate, each one declares only the operations it implements.

The choice is stored in [`standards.bian`](../../reference/configuration/#standardsbian) of `.cleanarch.yml`. It doesn't generate the aggregates, because you decide their fields.

## Add it to an existing project

```bash
./gradlew addServiceDomain --name=PaymentOrderInitiation --aggregates=Compliance
```

It also adds aggregates or operations to a service domain you already declared. It only changes `.cleanarch.yml` and keeps what was there. A microservice can have several service domains, but one is recommended.

## Generate the aggregates

```bash
./gradlew generateEntity --name=OrderInitiation --fields=amount:BigDecimal,currency:String
```

You don't need `--context`: the aggregate goes in its service domain's, `domain.model.paymentorderinitiation.orderinitiation`. One that isn't from BIAN is also valid; set its context with `--context`.

## Generate the operations

Each operation is a use case method and an endpoint. Copy the official route that `showServiceDomain` shows:

```bash
./gradlew generateUseCase --name=ExchangeOrder --methods="exchange:OrderInitiation:id:String"
./gradlew generateInputAdapter --name=OrderInitiation --type=rest --useCase=ExchangeOrder \
  --endpoints="/PaymentOrderInitiation/{paymentorderinitiationid}/OrderInitiation/{orderinitiationid}/Exchange:PUT:exchange:OrderInitiation:orderinitiationid:PATH:String"
```

## What it doesn't cover

- The official routes aren't generated on their own: you write them by hand in `--endpoints`.
- The fields of BIAN's aggregates and messages. `showServiceDomain` only lists the ISO 20022 types each service domain uses.
- Other BIAN versions: the catalog is the v14 one.

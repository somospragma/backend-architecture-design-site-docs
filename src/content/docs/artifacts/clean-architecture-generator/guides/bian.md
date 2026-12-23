---
title: Cómo usar BIAN
description: Busca el service domain de BIAN v14 que implementa tu microservicio, decláralo y genera sus agregados.
sidebar:
  order: 7
---

BIAN es un estándar opcional, disponible desde la versión `1.4.0`. Divide un banco en 258 service domains y define qué operaciones ofrece cada uno. El plugin trae el catálogo de BIAN v14 para que declares cuál implementa tu microservicio y nombres sus agregados como los nombra BIAN.

## Qué es opcional y qué no

- **DDD** va siempre: con o sin BIAN, `generateEntity` crea agregados dentro de un contexto delimitado.
- **BIAN** solo entra si lo pides. Sin `--serviceDomain`, el proyecto no trae nada de BIAN y tú eliges los nombres.
- **[ISO 20022](../iso-20022/)** es independiente: puedes usar uno, los dos o ninguno.

Así se traduce BIAN a DDD:

| BIAN | En el proyecto |
|---|---|
| Service domain | Un contexto delimitado, en `domain.model.<service domain en minúsculas>`. |
| Control record (CR) | El agregado principal. |
| Behavior qualifier (BQ) | Un agregado adicional. |
| Operación (`Initiate`, `Exchange`, `Retrieve`…) | Un método de un caso de uso, con su endpoint. |

## Busca tu service domain

Los dos comandos funcionan antes de `initCleanArch`, en una carpeta que solo tenga el plugin en `build.gradle.kts`. BIAN está en inglés, así que busca en inglés:

```bash
gradle listServiceDomains --search=payment
```

Mira los agregados y operaciones de uno:

```bash
gradle showServiceDomain --name=PaymentOrderInitiation
```

La salida, recortada:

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

## Decláralo al crear el proyecto

```bash
gradle initCleanArch --package=com.example.payments \
  --serviceDomain=PaymentOrderInitiation \
  --aggregates=PaymentOrderInitiationTransaction,OrderInitiation \
  --operations=OrderInitiation.Exchange
```

Este proyecto implementa todas las operaciones de `PaymentOrderInitiationTransaction` y solo `Exchange` de `OrderInitiation`.

- Sin `--aggregates`, toma los que nombre `--operations`. Si tampoco hay, el control record.
- Un agregado sin operaciones en `--operations` las toma todas.
- Una operación se escribe `Agregado.Operacion`. Con un solo agregado basta `Operacion`.
- `FiduciaryAgreement`, `InteractiveHelp` y `PartyAssetDirectory` no tienen control record: necesitan `--aggregates`.
- BIAN no publica operaciones para 16 service domains, y esos no se pueden usar. `showServiceDomain` lo avisa.
- Un nombre que no está en el catálogo falla con los valores válidos, antes de escribir archivos.

Si varios microservicios comparten un agregado, cada uno declara solo las operaciones que implementa.

La elección queda en [`standards.bian`](../../reference/configuration/#standardsbian) de `.cleanarch.yml`. No genera los agregados, porque sus campos los decides tú.

## Agrégalo a un proyecto existente

```bash
./gradlew addServiceDomain --name=PaymentOrderInitiation --aggregates=Compliance
```

Sirve también para sumar agregados u operaciones a un service domain que ya declaraste. Solo cambia `.cleanarch.yml` y conserva lo anterior. Un microservicio puede tener varios service domains, pero lo recomendado es uno.

## Genera los agregados

```bash
./gradlew generateEntity --name=OrderInitiation --fields=amount:BigDecimal,currency:String
```

No necesitas `--context`: el agregado queda en el de su service domain, `domain.model.paymentorderinitiation.orderinitiation`. Uno que no sea de BIAN también es válido; indica su contexto con `--context`.

## Genera las operaciones

Cada operación es un método de un caso de uso y un endpoint. Copia la ruta oficial que muestra `showServiceDomain`:

```bash
./gradlew generateUseCase --name=ExchangeOrder --methods="exchange:OrderInitiation:id:String"
./gradlew generateInputAdapter --name=OrderInitiation --type=rest --useCase=ExchangeOrder \
  --endpoints="/PaymentOrderInitiation/{paymentorderinitiationid}/OrderInitiation/{orderinitiationid}/Exchange:PUT:exchange:OrderInitiation:orderinitiationid:PATH:String"
```

## Lo que no cubre

- Las rutas oficiales no se generan solas: se escriben a mano en `--endpoints`.
- Los campos de los agregados y de los mensajes de BIAN. `showServiceDomain` solo lista los tipos de ISO 20022 que usa cada service domain.
- Otras versiones de BIAN: el catálogo es el de la v14.

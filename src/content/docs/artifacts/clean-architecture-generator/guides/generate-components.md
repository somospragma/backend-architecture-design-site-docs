---
title: Cómo generar entidades, casos de uso y adaptadores
description: El orden de trabajo, el formato de cada opción y cómo nombra el plugin lo que genera.
sidebar:
  order: 4
---

Con esta guía agregas a un proyecto existente una entidad, sus casos de uso y los adaptadores que los exponen y los persisten, en el orden en que dependen unos de otros.

## Antes de empezar

- El proyecto lo creó `initCleanArch`: los comandos leen la arquitectura, el paradigma y el paquete de `.cleanarch.yml`.
- Corre los comandos desde la raíz del proyecto.

## El orden

1. **Entidad**: los casos de uso y los adaptadores la usan.
2. **Caso de uso**: los adaptadores de entrada lo llaman.
3. **Adaptador de salida**: crea el gateway que el caso de uso necesita para persistir o consultar.
4. **Adaptador de entrada**: expone el caso de uso.

## 1. Genera la entidad

```bash
./gradlew generateEntity --name=Customer --fields="name:String,email:String,birthDate:LocalDate" --idType=UUID --context=customers
```

`generateEntity` genera un agregado DDD:

- `--fields` es una lista `campo:Tipo` separada por comas. El nombre va en PascalCase y los campos en camelCase.
- El plugin agrega un campo `id` del tipo de `--idType` (`String`, `Long` o `UUID`; por defecto `String`). Si declaras un campo `id`, lo ignora.
- `--context` es el contexto delimitado. Si no lo pones, usa el [service domain de BIAN](../bian/) que tiene el agregado, el único contexto declarado o el nombre del proyecto sin sufijo (`customer-service` → `customer`), en ese orden.
- Los tipos de `java.time` y `UUID` se importan solos.

Quedan, en el paquete `model` de la arquitectura:

- `customers/customer/Customer.java`: la raíz del agregado. Tiene getters y no setters; los cambios de estado van en métodos de comportamiento que escribes tú. `Customer.create(...)` crea uno nuevo y registra el evento `CustomerCreated`; el constructor público reconstruye uno que viene de la base de datos.
- `customers/customer/CustomerCreated.java`: el evento de creación.
- `shared/`: `AggregateRoot`, `DomainEvent` y `DomainException`, solo la primera vez.

El agregado queda en la sección `domain` de `.cleanarch.yml`, y los adaptadores de salida que generes con `--entity=Customer` lo importan desde su paquete.

### Value objects y eventos

Agrega al agregado los value objects y eventos que necesite:

```bash
./gradlew generateValueObject --name=Email --fields=value:String --aggregate=Customer
./gradlew generateDomainEvent --name=CustomerEmailChanged --fields=customerId:String,email:String --aggregate=Customer
```

Con `--context` en vez de `--aggregate`, quedan en el paquete del contexto para que los usen todos sus agregados. `DddRulesTest` verifica que los contextos y los agregados no dependan entre sí, que los agregados no tengan setters públicos y que los value objects y eventos sean inmutables.

## 2. Genera los casos de uso

```bash
./gradlew generateUseCase --name=RegisterCustomer \
  --methods="execute:Customer:customer:Customer|findById:Optional<Customer>:id:UUID|findAll:List<Customer>"
```

Qué genera:

- En hexagonal, el puerto `IRegisterCustomerUseCase` en el paquete de puertos y la clase `RegisterCustomerUseCase` que lo implementa. En onion, solo la clase.
- Los métodos de `--methods`, con sus tipos importados. Cada uno falla con `UnsupportedOperationException` hasta que escribas su lógica.
- No tienes que registrarlo: `UseCasesConfig` registra como bean toda clase del paquete de casos de uso cuyo nombre termine en `UseCase`, sin poner anotaciones de Spring en el dominio.

`--methods` es obligatoria. Su formato es `nombre:Retorno[:parametro:Tipo…]`, con los métodos separados por `|`:

- Los agregados y value objects se buscan en el dominio. Si dos contextos tienen el mismo tipo, escríbelo con su paquete.
- Un tipo que no existe en el proyecto sale como `Object`, con un aviso. Créalo antes con `generateEntity` o `generateValueObject`.
- En reactivo, `Customer` devuelve `Mono<Customer>`, `List<Customer>` devuelve `Flux<Customer>` y `void` devuelve `Mono<Void>`.

## 3. Genera el adaptador de salida

```bash
./gradlew generateOutputAdapter --name=Customer --entity=Customer --type=postgresql
```

- `--type` es uno de los [adaptadores de salida](../../driven-adapters/overview/). Por defecto, `redis`.
- `--entity` es la entidad que guarda o consulta.
- Si no existe, crea el gateway `I<Entidad>Gateway` en el paquete de puertos, que el adaptador implementa y el caso de uso usa.
- Crea una entidad de persistencia y un mapper MapStruct entre ella y la del dominio, para que el dominio no tenga anotaciones de base de datos.

## 4. Genera el adaptador de entrada

```bash
./gradlew generateInputAdapter --name=Customer --type=rest --useCase=RegisterCustomer \
  --endpoints="/customers:POST:execute:Customer:customer:BODY:Customer"
```

El adaptador REST publica las rutas que escribes, sin prefijo. En imperativo es un `@RestController`; en reactivo, un `Router` y un `Handler` funcionales. Los dos reciben el caso de uso en el constructor. Cada endpoint responde 501 hasta que lo implementes; lee [qué genera](../../entry-points/rest/#qué-genera).

`--endpoints` es obligatoria para `rest`. El formato es:

```text
/ruta:MÉTODO:metodoDelCasoDeUso:TipoDeRetorno[:parametro:ORIGEN:Tipo…]
```

- `MÉTODO`: `GET`, `POST`, `PUT`, `DELETE` o `PATCH`.
- `ORIGEN`: `PATH`, `BODY` o `QUERY`.
- La ruta empieza por `/`. Separa los endpoints con `|`.
- No puedes repetir un endpoint, darle dos cuerpos ni declarar un parámetro `PATH` que no esté en la ruta.

Los demás tipos no necesitan `--endpoints`. `--useCase` es el caso de uso que llaman, y `scheduled` no se genera sin él:

```bash
./gradlew generateInputAdapter --name=CustomerEvents --type=sqs-consumer --useCase=RegisterCustomer
./gradlew generateInputAdapter --name=CustomerCleanup --type=scheduled --useCase=RegisterCustomer
```

## Cómo nombra el plugin lo que genera

| Qué | Nombre | Ejemplo con `--name=Customer` |
|---|---|---|
| Paquete del adaptador | `--name` en minúsculas + `--type` sin guiones | `infrastructure.drivenadapters.customerpostgresql` |
| Clase principal | `--name` + sufijo del adaptador | `CustomerAdapter`, `CustomerHandler`, `CustomerController` |
| Clases secundarias | `--name` + nombre de la plantilla | `CustomerRepository`, `CustomerR2dbcConfig` |
| Módulo (solo `hexagonal-multi-granular`) | `--name` en minúsculas | `:customer` |

Las clases que genera cada adaptador están en su página, desde los [adaptadores de entrada](../../entry-points/overview/) y [de salida](../../driven-adapters/overview/).

## Qué toca cada adaptador fuera de su carpeta

- **`build.gradle.kts`** del módulo que lo contiene: sus dependencias, plugins de Gradle y dependencias de pruebas.
- **`application.yml`**: sus propiedades, combinadas con las existentes.
- **`settings.gradle.kts`**: solo en `hexagonal-multi-granular`, para registrar el módulo nuevo.

Antes de escribir, el plugin respalda `application.yml` y `build.gradle.kts` en `.cleanarch/backups/`. Si la generación falla, los restaura.

## Si algo falla

- **`Adapter metadata not found for: X`**: ese tipo de adaptador no existe. Usa uno de las tablas de [adaptadores de entrada](../../entry-points/overview/) o [de salida](../../driven-adapters/overview/).
- **`The following has evaluated to null or missing: useCaseType`**: falta `--useCase` en un adaptador `scheduled`.
- **`Endpoints are required`**: un adaptador `rest` necesita `--endpoints`.
- **`Not found in the domain, generated as Object`**: un tipo de `--methods` no existe en el dominio. Es un aviso: crea el tipo y cámbialo en el caso de uso y en su puerto.
- **El build falla en las pruebas de `architecture`**: alguna clase rompe una regla de la arquitectura. El mensaje de ArchUnit dice qué clase y qué regla; lee [qué verifican](../../reference/generated-project/#pruebas-de-arquitectura).

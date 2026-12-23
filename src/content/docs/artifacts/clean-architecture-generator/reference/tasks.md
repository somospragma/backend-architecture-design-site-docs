---
title: Tareas de Gradle
description: Todas las tareas del plugin, sus opciones, valores por defecto y validaciones.
sidebar:
  order: 6
---

Todas las tareas están en el grupo `clean architecture` (`./gradlew tasks --group "clean architecture"`). Ninguna hace preguntas: todo se pasa con opciones `--opcion=valor`. Las opciones booleanas son *flags*: se activan con `--opcion` y se desactivan con `--no-opcion`.

## initCleanArch

Crea el proyecto en la carpeta actual y escribe `.cleanarch.yml`.

| Opción | Obligatoria | Por defecto | Valores |
|---|---|---|---|
| `--package` | Sí | | Paquete base, por ejemplo `com.example.orders`. Cada segmento en minúsculas, empezando por letra. |
| `--architecture` | No | `hexagonal-single` | `hexagonal-single`, `hexagonal-multi`, `hexagonal-multi-granular`, `onion-single` |
| `--paradigm` | No | `reactive` | `reactive`, `imperative` |
| `--framework` | No | `spring` | `spring` |
| `--standards` | No | | Estándares opcionales separados por comas, por ejemplo `iso20022`. Desde `1.3.0`. |
| `--serviceDomain` | No | | Service domain de BIAN v14 que implementa el proyecto. Desde `1.4.0`. |
| `--aggregates` | No | el control record | Agregados del service domain, separados por comas. Necesita `--serviceDomain`. |
| `--operations` | No | todas las de cada agregado | Operaciones separadas por comas: `Agregado.Operacion`, o solo `Operacion` si hay un agregado. Necesita `--serviceDomain`. |

- El nombre del proyecto es `rootProject.name` (o el nombre de la carpeta) y tiene que cumplir `[a-z][a-z0-9-]*`.
- La carpeta tiene que estar vacía. Solo se permiten `build.gradle(.kts)`, `settings.gradle(.kts)`, `gradlew`, `gradlew.bat`, `gradle/`, `.gradle/`, `build/`, `.git`, `.gitignore` y un `.cleanarch.yml` sin sección `project`.
- Falla si `.cleanarch.yml` ya tiene un proyecto.
- Las opciones de BIAN se validan contra el catálogo antes de escribir archivos. Sus reglas están en la [guía de BIAN](../../guides/bian/#decláralo-al-crear-el-proyecto).

```bash
gradle initCleanArch --package=com.example.orders --architecture=hexagonal-multi --paradigm=imperative
```

## listStandards

Disponible desde `1.3.0`. Muestra los estándares opcionales que ofrecen las plantillas y marca los que usa el proyecto. Funciona antes de `initCleanArch`. DDD no aparece porque va en todos los proyectos. BIAN tampoco, porque necesita un service domain: se elige con `initCleanArch --serviceDomain` o `addServiceDomain`.

```bash
./gradlew listStandards
```

## addStandard

Disponible desde `1.3.0`. Agrega un estándar a un proyecto existente: sus archivos, sus dependencias y su entrada en `.cleanarch.yml`.

| Opción | Obligatoria | Por defecto | Valores |
|---|---|---|---|
| `--name` | Sí | | Un nombre de `listStandards`, por ejemplo `iso20022`. |

```bash
./gradlew addStandard --name=iso20022
```

No sobrescribe: si uno de los archivos ya existe, falla y no cambia nada. En un proyecto creado con un plugin anterior a `1.3.0`, ejecuta después `./gradlew validateStructure`.

## listServiceDomains

Disponible desde `1.4.0`. Busca entre los 258 service domains de BIAN v14. Funciona antes de `initCleanArch`. El catálogo viene con las plantillas (`v1.0.12` o posterior), así que no consulta a BIAN.

| Opción | Obligatoria | Valores |
|---|---|---|
| `--search` | No | Palabras, en inglés, que se buscan en el nombre, la descripción y los agregados. Tienen que estar todas. Sin ella, lista todos. |

```bash
./gradlew listServiceDomains --search=payment
```

## showServiceDomain

Disponible desde `1.4.0`. Muestra los agregados de un service domain, sus operaciones con la ruta oficial y los tipos de ISO 20022 que usa. Funciona antes de `initCleanArch`.

| Opción | Obligatoria | Valores |
|---|---|---|
| `--name` | Sí | Service domain, sin distinguir mayúsculas ni espacios. Si no existe, falla y propone los más parecidos. |

```bash
./gradlew showServiceDomain --name=PaymentOrderInitiation
```

## addServiceDomain

Disponible desde `1.4.0`. Agrega un service domain a un proyecto existente, o más agregados y operaciones de uno que ya tiene. Solo cambia `.cleanarch.yml` y conserva lo declarado.

| Opción | Obligatoria | Por defecto | Valores |
|---|---|---|---|
| `--name` | Sí | | Service domain. |
| `--aggregates` | No | el control record | Como en `initCleanArch`. |
| `--operations` | No | todas las de cada agregado | Como en `initCleanArch`. |

```bash
./gradlew addServiceDomain --name=PaymentOrderInitiation --aggregates=Compliance
```

## generateEntity

Crea la raíz de un agregado DDD y su evento de creación, y declara el agregado en la sección `domain` de `.cleanarch.yml`.

| Opción | Obligatoria | Por defecto | Valores |
|---|---|---|---|
| `--name` | Sí | | PascalCase: `[A-Z][a-zA-Z0-9]*` |
| `--fields` | Sí | | `campo:Tipo,campo:Tipo`, en camelCase. El `id` lo agrega el plugin. |
| `--context` | No | el contexto del agregado si ya existe, el service domain de BIAN que lo tiene, el único contexto declarado o el nombre del proyecto sin sufijo (`payments-service` → `payments`) | Una palabra en minúsculas: `[a-z][a-z0-9]*`, distinta de `shared`. |
| `--idType` | No | `String` | `String` (un UUID en texto), `UUID` o `Long`. Con `String` y `UUID`, `create` genera el id; con `Long`, lo recibe. |
| `--packageName` | No | el paquete `model` de la arquitectura | Paquete base del modelo; el contexto y el agregado van debajo. |
| `--hasId` | No | | Se ignora desde `1.2.0`: un agregado siempre tiene id. |

Genera, en el paquete `model`:

- `<contexto>/<agregado>/<Nombre>.java`: la raíz. Tiene getters y métodos de comportamiento, no setters. `create(...)` registra el evento `<Nombre>Created`, y el constructor público reconstruye uno que ya existe.
- `<contexto>/<agregado>/<Nombre>Created.java`: el evento de creación, un record.
- `shared/AggregateRoot.java`, `shared/DomainEvent.java` y `shared/DomainException.java`, si faltan.

Un agregado solo puede estar en un contexto: si ya existe en otro, la tarea falla.

```bash
./gradlew generateEntity --name=Order --fields="customerId:String,total:BigDecimal" --idType=UUID --context=sales
```

## generateValueObject

Disponible desde `1.2.0`. Crea un value object: un record inmutable que valida sus valores en el constructor.

| Opción | Obligatoria | Valores |
|---|---|---|
| `--name` | Sí | PascalCase. |
| `--fields` | Sí | `campo:Tipo,campo:Tipo`. |
| `--aggregate` | No | Lo pone en el paquete de ese agregado. |
| `--context` | No | Lo pone en el paquete del contexto, compartido por sus agregados. |

Sin `--aggregate` ni `--context`, usa el único agregado declarado; si hay varios, falla y los lista. Si el archivo ya existe, también falla.

```bash
./gradlew generateValueObject --name=Money --fields=amount:BigDecimal,currency:String --aggregate=Order
```

## generateDomainEvent

Disponible desde `1.2.0`. Crea un evento de dominio: un record que implementa `DomainEvent`, con su instante `occurredOn`. Nómbralo en pasado.

Tiene las mismas opciones que `generateValueObject`, pero `--fields` es opcional.

```bash
./gradlew generateDomainEvent --name=OrderPaid --fields=orderId:String,total:BigDecimal --aggregate=Order
```

## generateUseCase

Crea un caso de uso y, en las arquitecturas hexagonales, su puerto de entrada. Cada método falla con `UnsupportedOperationException` hasta que lo implementes.

| Opción | Obligatoria | Por defecto | Valores |
|---|---|---|---|
| `--name` | Sí | | Nombre sin el sufijo `UseCase`: `CreateOrder` crea `CreateOrderUseCase`. |
| `--methods` | Sí | | `metodo:Retorno[:param:Tipo…]`. Parámetros separados por `:`, métodos por `\|`. Los tipos del dominio se importan; uno que no existe sale como `Object`, con un aviso. |
| `--generatePort` | No | activado | `--no-generatePort` no crea la interfaz. Solo para onion: en hexagonal la clase implementa el puerto y sin él no compila. |
| `--generateImpl` | No | activado | `--no-generateImpl` no crea la clase. No puedes desactivar las dos. |
| `--packageName` | No | el paquete de puertos o de casos de uso | Tiene que empezar por el paquete base. |

```bash
./gradlew generateUseCase --name=CreateOrder \
  --methods="execute:Order:order:Order|findById:Optional<Order>:id:UUID|findAll:List<Order>"
```

En reactivo, `Order` devuelve `Mono<Order>`, `List<Order>` devuelve `Flux<Order>` y `void` devuelve `Mono<Void>`.

## generateOutputAdapter

Crea un adaptador de salida, su gateway si falta, su entidad de persistencia y su mapper.

| Opción | Obligatoria | Por defecto | Valores |
|---|---|---|---|
| `--name` | Sí | | Nombre del adaptador, por ejemplo `Order`. |
| `--entity` | Sí | | Entidad del dominio que guarda o consulta. |
| `--type` | No | `redis` | Uno de los [adaptadores de salida](../../driven-adapters/overview/). |
| `--methods` | No | | Se valida con el formato de `generateUseCase`, pero no se usa: el gateway nuevo sale vacío. |
| `--packageName` | No | `<paquete base>.infrastructure.drivenadapters.<nombre><tipo>` | Paquete completo. |

```bash
./gradlew generateOutputAdapter --name=Order --entity=Order --type=mongodb
```

## generateInputAdapter

Crea un adaptador de entrada que llama a un caso de uso.

| Opción | Obligatoria | Por defecto | Valores |
|---|---|---|---|
| `--name` | Sí | | Nombre del adaptador, por ejemplo `Order`. |
| `--type` | No | `rest` | Uno de los [adaptadores de entrada](../../entry-points/overview/). |
| `--useCase` | Para `scheduled` | | Caso de uso que llama, sin el sufijo `UseCase`. En `rest` es opcional, pero sin él no se inyecta. |
| `--endpoints` | Solo para `rest` | | `/ruta:MÉTODO:metodo:Retorno[:param:ORIGEN:Tipo…]`, separados por `\|`. `MÉTODO`: `GET`, `POST`, `PUT`, `DELETE`, `PATCH`. `ORIGEN`: `PATH`, `BODY`, `QUERY`. Lee [qué genera cada endpoint](../../entry-points/rest/#qué-genera). |
| `--packageName` | No | `<paquete base>.infrastructure.entrypoints.<nombre><tipo>` | Paquete completo. |

```bash
./gradlew generateInputAdapter --name=Order --type=rest --useCase=CreateOrder \
  --endpoints="/orders:POST:execute:Order:order:BODY:Order|/orders/{id}:GET:findById:Order:id:PATH:UUID"
```

## listComponents

Lista los casos de uso y adaptadores del proyecto. No tiene opciones. No muestra los agregados: están en la sección `domain` de `.cleanarch.yml`.

En `hexagonal-multi-granular` y en `onion-single` la lista puede quedar incompleta, porque busca en las rutas de `hexagonal-single`.

## validateStructure

Copia las pruebas de arquitectura de las plantillas al proyecto y corre `./gradlew test --tests '*architecture*'`. Sirve para traer las reglas de una versión nueva de las plantillas. No tiene opciones.

## validateTemplates

Revisa que las plantillas estén completas. Es para quien mantiene las plantillas.

| Opción | Valores |
|---|---|
| `--architecture` | Revisa solo esa arquitectura. |
| `--adapter` | Revisa solo ese adaptador. |

Sin opciones, revisa todo.

## updateTemplates

Borra la caché de plantillas y la memoria del último tag, para que la siguiente generación vuelva a consultar GitHub. En modo `developer` no hace nada. No tiene opciones.

## clearTemplateCache

Borra la caché de plantillas en `~/.cleanarch/templates-cache/` y muestra cuánto espacio liberó. No tiene opciones.

---
title: Quick start
description: Create a hexagonal microservice with an entity, a use case, MongoDB and a REST endpoint in under 10 minutes.
sidebar:
  order: 2
---

When you finish, you will have a reactive Spring Boot service with an entity, a use case, a MongoDB adapter and a REST API with `POST /products`, with its architecture tests passing. What is left for you to write is marked with `TODO`.

## Requirements

- JDK `21`.
- Gradle `8.5` or later installed, only for the first command. After that you use the wrapper the plugin generates (Gradle `8.14.1`).
- Access to `api.github.com` and `codeload.github.com`: the plugin downloads the templates from GitHub. Without network, read [how to work offline](../guides/template-versions/#how-to-work-offline).

## 1. Prepare the folder

The plugin only creates projects in an empty folder. Create one with the service name, in lowercase and with hyphens:

```bash
mkdir product-service && cd product-service
```

Create `settings.gradle.kts`:

```kotlin
rootProject.name = "product-service"
```

Create `build.gradle.kts`:

```kotlin
plugins {
    id("co.com.pragma.archetype-generator") version "1.4.0"
}
```

## 2. Create the project

```bash
gradle initCleanArch --package=com.example.productservice --architecture=hexagonal-single --paradigm=reactive
```

The plugin downloads the latest templates tag, replaces the two previous files with the project's own and writes `.cleanarch.yml` with the architecture and the paradigm. From here on, use `./gradlew`.

## 3. Add the domain

An aggregate with two fields, in the `catalog` context:

```bash
./gradlew generateEntity --name=Product --fields=name:String,price:Double --context=catalog
```

A use case to create products:

```bash
./gradlew generateUseCase --name=CreateProduct --methods=execute:Product:product:Product
```

You get `domain/model/catalog/product/Product.java` (the aggregate root), `domain/model/catalog/product/ProductCreated.java` (its creation event), the base classes in `domain/model/shared/`, `domain/ports/ICreateProductUseCase.java` and `domain/usecases/CreateProductUseCase.java`. The use case has the method you asked for, `Mono<Product> execute(Product product)`, and fails with `UnsupportedOperationException` until you write its logic.

## 4. Add the adapters

The MongoDB output adapter, which also creates the `IProductGateway` gateway:

```bash
./gradlew generateOutputAdapter --name=Product --entity=Product --type=mongodb
```

The REST input adapter:

```bash
./gradlew generateInputAdapter --name=Product --type=rest --useCase=CreateProduct --endpoints="/products:POST:execute:Product:product:BODY:Product"
```

- The MongoDB adapter implements `IProductGateway` with `save`, `findById`, `findAll`, `deleteById`, `existsById`, `count` and `deleteAll` on top of a Spring Data repository.
- The REST adapter publishes `POST /products`, with one record for the request and another for the response. Add their fields and call the use case: until then it answers 501.
- Each adapter adds its dependencies to `build.gradle.kts` and its properties to `application.yml`.

## 5. Try it

```bash
./gradlew build -x pitest -x dependencyCheckAnalyze
```

The build compiles and runs the tests, including the ArchUnit ones that check the domain doesn't depend on Spring or on the adapters. It should end in `BUILD SUCCESSFUL`. The two `-x` skip mutation testing and the OWASP analysis, which take several minutes; run them in your pipeline.

To see everything you generated:

```bash
./gradlew listComponents
```

## Next step

- [Choose the architecture](../guides/architectures/) that best fits your service.
- See every option of each command in the [tasks reference](../reference/tasks/).
- Review the available [input](../entry-points/overview/) and [output adapters](../driven-adapters/overview/).

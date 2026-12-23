---
name: Clean Architecture Generator
summary:
  es: Plugin de Gradle que genera microservicios con arquitectura hexagonal u onion, y sus adaptadores.
  en: Gradle plugin that generates microservices with hexagonal or onion architecture, and their adapters.
description:
  es: Crea el proyecto con sus capas, pruebas de arquitectura con ArchUnit y la configuración de calidad. Después genera agregados DDD, value objects, eventos de dominio, casos de uso y adaptadores (REST, GraphQL, gRPC, SQS, Kafka, MongoDB, PostgreSQL, Redis, DynamoDB) en Spring Boot reactivo o imperativo. BIAN v14 e ISO 20022 son opcionales.
  en: It creates the project with its layers, ArchUnit architecture tests and quality setup. Then it generates DDD aggregates, value objects, domain events, use cases and adapters (REST, GraphQL, gRPC, SQS, Kafka, MongoDB, PostgreSQL, Redis, DynamoDB) on reactive or imperative Spring Boot. BIAN v14 and ISO 20022 are optional.
install: id("co.com.pragma.archetype-generator") version "1.4.0"
kind: plugin
disciplines: [backend, dx]
languages: [java, kotlin]
technologies: [spring-boot, spring-webflux, gradle]
origin: official
owners: [somospragma/backend-chapter]
repository: https://github.com/somospragma/backend-architecture-design-archetype-generator-core
registry:
  type: gradle-plugin-portal
  id: co.com.pragma.archetype-generator
  url: https://plugins.gradle.org/plugin/co.com.pragma.archetype-generator
status: stable
license: Apache-2.0
docs:
  mode: hosted
tags: [arquitectura limpia, clean architecture, hexagonal, onion, microservicio, microservice, generador, scaffold, adaptadores, adapters, archunit, kafka, ddd, bian, iso 20022, pagos, payments]
lastReviewed: 2026-12-23
---

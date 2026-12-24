---
title: Introduction
description: What Pragma Sonar Clean Code solves, who it is for, and its limits.
sidebar:
  order: 1
---

Pragma Sonar Clean Code guides an AI agent to prevent and fix SonarQube findings in Java and Angular/TypeScript projects.

The official source lives in the [`.claude/skills/pragma-sonar-clean-code`](https://github.com/somospragma/backend-architecture-design-site-docs/tree/main/.claude/skills/pragma-sonar-clean-code) folder of the [Pragma Hub repository](https://github.com/somospragma/backend-architecture-design-site-docs). `jhcaraba-pragma` is the owner responsible for maintaining it. Available since `0.1.0`.

## When to use it

- You create or migrate Java services with Gradle, Spring Boot, and WebFlux, or Angular/TypeScript applications.
- You maintain SonarQube quality profiles.
- You prepare an analysis before running the pipeline.

## When not to use it

- You need the SonarQube verdict on code that has not been analyzed yet. Publish the change, wait for the pipeline, and query with `sonar-check.sh`.
- You work in a language without a bundled profile. Add one with [How to add a profile](./guides/agregar-perfil/).

## Targets

| Indicator | Internal target |
|---|---|
| Open code smells, bugs, and vulnerabilities | `0` |
| Security hotspots to review | `0` |
| Quality Gate | `OK` |
| Overall SonarQube coverage | From `90%` to `100%` |

Overall coverage combines lines and branches. Line coverage at or above `90%` does not pass when overall combined coverage is below `90%`.

## How it works

- The offline verifier reads dated profile snapshots and detects a subset of their rules before code is published.
- The live check reads issues, hotspots, Quality Gate, and coverage from the latest analysis received by SonarQube.
- The update workflow compares local XML snapshots with an exported profile and records changes.
- `profiles/_template/` supports other languages without changing scripts for discovery and basic validation.

## Limits

The offline check is approximate. It covers 42 of 607 Java rules and 15 of 184 TypeScript rules in the current snapshots. It does not replace SonarQube semantic analysis.

The live check does not analyze local files. It reports the latest available analysis for the requested branch or pull request. Do not claim zero findings until SonarQube has analyzed that code revision.

The Java `PracticesIngSw` profile is marked `DEPRECATED`. No successor has been confirmed, and the skill does not guess one.

## Next step

Follow the [quick start](./quick-start/), then open the [Java migration guide](./guides/migracion-java/) or the [CLI reference](./reference/cli/).

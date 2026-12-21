---
title: Profile reference
description: Included profiles, rule counts, and the actual scope of offline checks.
sidebar:
  order: 2
---

## Included snapshots

| Id | Quality Profile | Language | Rules | Snapshot | Status |
|---|---|---|---:|---|---|
| `java-practicesingsw` | `PracticesIngSw` | Java | 607 | 2026-11-13 | Marked `DEPRECATED`; successor unknown |
| `typescript-sonarway-ingsw` | `Sonar way - IngSW` | TypeScript | 184 | 2026-11-13 | No recorded deprecation notice |

Counts come from the `<rule>` elements in each authorized XML. `profile.json` records the date, SHA-256 hash, source extensions, thresholds, and coverage settings.

## Partial static coverage

| Profile | Approximate offline checks | Rules requiring SonarQube |
|---|---:|---:|
| Java | 42 of 607, `6.9%` | 565 |
| TypeScript | 15 of 184, `8.2%` | 169 |

The offline verifier uses regular expressions and structural counts. It can detect selected forbidden APIs, size limits, names, and security patterns. It does not reproduce the server AST, data flow, or plugins.

## Why SonarQube is authoritative

Only the published SonarQube analysis can confirm all open issues, hotspots to review, the assigned Quality Gate, overall and new-code coverage, and the profile actually assigned to the project.

Offline exit code `0` only means no error was found within the verifier's limited scope. It does not mean all 607 or 184 rules passed.

## Overall coverage

The target is `90%` to `100%` for the overall metric. JaCoCo and lcov checks combine lines and branches. Live branch checks require `coverage` and available `new_coverage`; pull requests require `new_coverage`.

The check must fail below `90%` overall even when `line_coverage` reaches or exceeds `90%`.

Follow [How to update profiles](../../guides/actualizar-perfiles/) monthly and after server, profile, or gate changes. Never guess the `PracticesIngSw` replacement.

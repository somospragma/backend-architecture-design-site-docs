---
title: Changelog
description: Pragma Sonar Clean Code changes, newest first.
sidebar:
  order: 99
---

## 0.2.0 — 2026-12-10
### Added
- The offline verifier checks weak algorithms, CORS with `"*"`, and `catch (Throwable)`. As heuristics with WARNING level it covers disabled CSRF, concatenated SQL, literal secrets, and non-cryptographic random generators.
- The offline check covers 42 of 607 Java rules and 15 of 184 TypeScript rules.
- The skill description states when to activate it.
### Fixed
- `tests/run-tests.sh` can run again on an installed copy that was already used.
- `sync-profiles.sh` exits with `2` when it cannot reach Sonar. It used to report "differences".
- `--cobertura` prints the report date and warns when it is older than the code.

## 0.1.0 — 2026-11-13

### Added

- Java and Angular/TypeScript skill targeting zero issues and zero hotspots to review.
- `PracticesIngSw` snapshot with 607 rules and `Sonar way - IngSW` with 184 rules.
- Offline verifier, live queries, Quality Gate reader, and secure personal access workflow.
- Overall combined coverage target from `90%` to `100%`.
- Extensible profile template.
- `hosted` documentation in Spanish and English.
- Required `SONARQUBE_URL` for live queries: the skill publishes no default host.
- Clarification that offline checks cover only part of each profile.
- Notice that `PracticesIngSw` is marked `DEPRECATED` with no confirmed successor.
- Clarification that known Quality Gate conditions differ from the stricter internal target.
- Confirmed authorization to include the corporate XML files in this contribution.

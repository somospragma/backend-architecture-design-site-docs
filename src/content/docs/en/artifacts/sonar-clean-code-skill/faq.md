---
title: Frequently asked questions
description: Answers about coverage, profiles, access, offline analysis, and publication.
sidebar:
  order: 90
---

## Does the offline check prove full profile compliance?

No. It checks approximately 42 of 607 Java rules and 15 of 184 TypeScript rules. SonarQube is authoritative. Read the [profile reference](../reference/perfiles/).

## Which coverage must reach 90%?

The overall combined SonarQube coverage, including lines and branches. A result below `90%` fails even if line coverage alone reaches `90%`.

## Does offline mode need personal access?

No. `verificar_umbrales.py`, `profile-diff.py diff`, and `sync-profiles.sh --offline` use no network or credential.

## What happens without access in sonar-check.sh?

It runs the offline check and exits with `3` when that check is clean, so the result cannot be mistaken for a successful live validation.

## Can I pass a value through --token?

No. Every script rejects it. Follow the [secure credential guide](../guides/token-seguro/).

## Does a live query analyze local changes?

No. It reads the latest analysis received for a branch or PR. Publish through the normal team workflow and wait for the pipeline first.

## What should I do about deprecated PracticesIngSw?

Check the assigned profile with `scripts/sync-profiles.sh --project-key my-project`. Do not guess a successor. Confirm it with the responsible team.

## Can I add another language?

Yes. Copy `profiles/_template/`, add `profile.json`, XML, and `reference.md`, and regenerate the index. Basic extension requires no script edits. Read [How to add a profile](../guides/agregar-perfil/).

## Does the Quality Gate already require zero issues and 90%?

Not necessarily. The skill adds the stricter target of zero issues, zero hotspots to review, and `90-100%` overall coverage. Read the [Quality Gate reference](../reference/quality-gate/).

## Which URL do I use in SONARQUBE_URL?

The HTTPS URL of your SonarQube server, the same one as `sonar.host.url` in your pipeline. The skill ships no default because that host is internal to each organization. For example: `export SONARQUBE_URL="https://sonar.example.com"`.

## Are the corporate XML files authorized?

Yes. The owner confirmed their inclusion in this contribution. The confirmed license is Apache-2.0 and the origin is `official`.

## Where is the repository?

The official source is at `.claude/skills/pragma-sonar-clean-code` in the public `https://github.com/somospragma/backend-architecture-design-site-docs` repository.

## Who maintains the artifact?

`jhcaraba-pragma` is the owner registered in the entry and is responsible for artifact updates.
## What does exit code 4 mean and what do I do?
SonarQube did not answer (timeout, DNS, or refused connection). This server usually requires a VPN or corporate network: connect it and run the command again. Meanwhile use `verificar_umbrales.py`, which needs no network. Code `5` is a TLS certificate failure; set `SONARQUBE_CA_BUNDLE` and never turn verification off.

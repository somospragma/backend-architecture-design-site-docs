---
title: How to update profiles
description: Compare snapshots with SonarQube and record every rule or threshold change.
sidebar:
  order: 4
---

The current snapshots are dated 2026-11-13. Review them monthly and whenever SonarQube, a Quality Profile, an assigned profile, or a Quality Gate changes.

## Account for the Java status

`PracticesIngSw` is marked `DEPRECATED`, and its successor is unknown. Do not rename or replace it until the responsible team and the assigned project profile confirm the change.

## 1. Compare without writing

```bash
scripts/sync-profiles.sh
scripts/sync-profiles.sh --profile java-practicesingsw --project-key my-project
```

The script downloads a temporary copy, compares rules, parameters, types, and severities, and exits with `1` on differences. Without `--apply` it changes no snapshot.

For two authorized local XML files:

```bash
scripts/sync-profiles.sh --offline old-profile.xml new-profile.xml
```

## 2. Review the diff

Explain each change and determine whether it affects the verifier, examples, or documentation. `profile-diff.py` does not compare MQR `impacts`; review those separately when applicable.

## 3. Apply and reindex

```bash
scripts/sync-profiles.sh --apply --fecha AAAA-MM-DD
python3 scripts/profile-diff.py reindex --apply
```

Delete the `.bak` copy after review and never publish it.

## 4. Synchronize documentation

Update `profile.json`, `profiles/index.json`, the readable profile reference, `CHANGELOG.md`, the Hub entry `lastReviewed`, and every hosted page that cites dates, counts, or thresholds.

## 5. Validate without credentials

```bash
env -u SONARQUBE_TOKEN tests/run-tests.sh
scripts/check-no-secrets.sh
```

Run the live comparison separately only when an authorized person has configured access.

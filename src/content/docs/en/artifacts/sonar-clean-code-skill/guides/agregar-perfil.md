---
title: How to add a profile
description: Extend the skill to another language from the template without changing existing scripts.
sidebar:
  order: 5
---

Each profile lives in an independent folder. Discovery ignores `profiles/_template/` and loads every valid profile folder.

## 1. Copy the template

```bash
cp -R profiles/_template profiles/python-sonarway-ingsw
```

Use a lowercase, hyphenated identifier.

## 2. Add the required files

```text
profiles/python-sonarway-ingsw/
├── profile.json
├── Sonar_way_IngSW_py.xml
└── reference.md
```

Fill every template marker. Set the exact profile name and language key, source extensions, exclusions, test markers, analyzer, overall coverage report, and known forbidden APIs. Leave derived counts and hashes to the tools.

Use an XML exported through an approved channel. Never put personal access in a URL, argument, filename, or repository.

## 3. Generate derived metadata

```bash
python3 scripts/profile-diff.py refresh profiles/python-sonarway-ingsw --fecha AAAA-MM-DD --apply
python3 scripts/profile-diff.py reindex --apply
```

Create `reference.md` with the exact name, language, date, rule count, thresholds, security rules, coverage, and offline limitations.

## 4. Test without changing scripts

```bash
scripts/sync-profiles.sh --list
python3 scripts/verificar_umbrales.py --raiz /path/project --perfil python-sonarway-ingsw
env -u SONARQUBE_TOKEN tests/run-tests.sh
```

Basic discovery and validation work with `analyzer: none` or `analyzer: generic` without editing `sync-profiles.sh`, `profile-diff.py`, or `verificar_umbrales.py`. A language-specific analyzer is a separate code feature and requires dedicated examples and tests.

Finally update the profile table, changelog, README, and the Hub entry languages and technologies.

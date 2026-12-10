---
title: How to handle your access securely
description: Create, store, rotate, and revoke a personal SonarQube credential without exposing it.
sidebar:
  order: 1
---

Always use your own credential with the minimum permissions needed to read your projects. Use the value that SonarQube shows only once. Never put it in versioned files or shared examples.

## Create your access

1. Open `<SONARQUBE_URL>/account/security`, where `<SONARQUBE_URL>` is the URL of your SonarQube server. It is the same as `sonar.host.url` in your pipeline. This guide does not publish that host because it is internal to each organization.
2. Create a **User Token** with a recognizable name.
3. Choose an expiration from 30 to 90 days.
4. Copy the value once and store it with one of the methods below.

## Use the secure setup script

```bash
export SONARQUBE_URL="https://sonar.example.com"
scripts/setup-token.sh
scripts/setup-token.sh --status
```

Replace `https://sonar.example.com` with the URL of your server. Without that variable, the script exits with `2`.

The script reads without echo, validates the value, and prefers the system keychain. It falls back to a local file with mode `600` when no compatible keychain exists.

## Store it in macOS Keychain

```bash
security add-generic-password -a "$USER" -s sonarqube-bancolombia -U -w
```

## Store it with secret-tool on Linux

```bash
secret-tool store --label="SonarQube" service sonarqube-bancolombia
```

Both commands request the value interactively.

## Store it as a Windows user variable

Run in PowerShell:

```powershell
[Environment]::SetEnvironmentVariable('SONARQUBE_TOKEN', (Read-Host 'Token'), 'User')
```

WSL and Git Bash can read this user variable through PowerShell.

## Use a mode 600 file

```bash
mkdir -p ~/.config/sonarqube-bancolombia
chmod 700 ~/.config/sonarqube-bancolombia
umask 077
printf 'Sonar token: '
read -r -s T
printf '\n'
printf '%s\n' "$T" > ~/.config/sonarqube-bancolombia/token
unset T
chmod 600 ~/.config/sonarqube-bancolombia/token
```

The scripts reject file modes wider than `600` or `400`.

## Use a session variable as a last resort

```bash
read -r -s SONARQUBE_TOKEN
printf '\n'
export SONARQUBE_TOKEN
```

Do not type the value directly into the command or store it in a published shell profile.

## Keep TLS validation enabled

For a private CA, set only the public certificate path:

```bash
export SONARQUBE_CA_BUNDLE=/path/corporate-ca.pem
```

There is no option to skip certificate or host-name verification.

## Rotate and revoke

Renew before expiration, run `scripts/setup-token.sh` with the new value, and revoke the old credential on the security page. If exposure is suspected, revoke first. Deleting a message, screenshot, or commit is not enough.

Never place the value in command arguments, prompts, chats, screenshots, repositories, logs, or shared configuration. Run `scripts/check-no-secrets.sh` before publishing.

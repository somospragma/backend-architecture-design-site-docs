---
title: Cómo manejar tu acceso de forma segura
description: Crea, guarda, rota y revoca una credencial personal de SonarQube sin exponerla.
sidebar:
  order: 1
---

Usa siempre una credencial propia con los permisos mínimos para leer tus proyectos. Usa el valor que SonarQube muestra una sola vez y no lo escribas en archivos versionados ni en ejemplos compartidos.

## Crea tu acceso

1. Entra a `<SONARQUBE_URL>/account/security`, donde `<SONARQUBE_URL>` es la URL de tu servidor SonarQube. Es la misma de `sonar.host.url` en tu pipeline. Esta guía no publica ese host porque es interno de cada organización.
2. Crea un **User Token** con un nombre que puedas reconocer.
3. Elige una expiración de 30 a 90 días.
4. Copia el valor una sola vez y guárdalo con uno de los métodos de abajo.

La credencial hereda los permisos de tu usuario. No pidas una credencial de otra persona.

## Usa el instalador seguro

La opción recomendada es:

```bash
export SONARQUBE_URL="https://sonar.example.com"
scripts/setup-token.sh
```

Reemplaza `https://sonar.example.com` por la URL de tu servidor. Sin esa variable, el script termina con código `2`.

El script lee el valor sin eco, lo valida y prefiere el llavero del sistema. Si no hay llavero compatible, crea un archivo local con permisos `600`. Comprueba el estado con:

```bash
scripts/setup-token.sh --status
```

## Guárdalo en macOS Keychain

Este comando abre una entrada sin poner el valor en el historial:

```bash
security add-generic-password -a "$USER" -s sonarqube-bancolombia -U -w
```

## Guárdalo con secret-tool en Linux

```bash
secret-tool store --label="SonarQube" service sonarqube-bancolombia
```

`secret-tool` solicita el valor de forma interactiva.

## Guárdalo como variable de usuario en Windows

Ejecuta en PowerShell:

```powershell
[Environment]::SetEnvironmentVariable('SONARQUBE_TOKEN', (Read-Host 'Token'), 'User')
```

WSL y Git Bash pueden leer esa variable mediante PowerShell. No la agregues a un archivo del repositorio.

## Usa un archivo con permisos 600

Si no tienes un llavero compatible:

```bash
mkdir -p ~/.config/sonarqube-bancolombia
chmod 700 ~/.config/sonarqube-bancolombia
umask 077
printf 'Token de Sonar: '
read -r -s T
printf '\n'
printf '%s\n' "$T" > ~/.config/sonarqube-bancolombia/token
unset T
chmod 600 ~/.config/sonarqube-bancolombia/token
```

Los scripts rechazan permisos más abiertos que `600` o `400`.

## Usa una variable de la sesión como último recurso

```bash
read -r -s SONARQUBE_TOKEN
printf '\n'
export SONARQUBE_TOKEN
```

La variable dura en esa sesión. Evita escribir su valor directamente en la línea de comandos o en un perfil de shell que se publique.

## Configura una CA sin desactivar TLS

Si tu red usa una CA propia, exporta solo la ruta del certificado público:

```bash
export SONARQUBE_CA_BUNDLE=/ruta/ca-corporativa.pem
```

No existe una opción para omitir la validación del certificado o del nombre del host.

## Rota y revoca

1. Programa la renovación antes de la fecha de expiración.
2. Genera una credencial nueva.
3. Ejecuta otra vez `scripts/setup-token.sh` y reemplaza la anterior.
4. Revoca la credencial vieja en la página de seguridad.

Si sospechas una exposición, revoca primero. Borrar un mensaje, una captura o un commit no elimina el riesgo.

## No lo expongas

Nunca pongas el valor en:

- un argumento de línea de comandos;
- un prompt o chat con un agente;
- una captura o grabación;
- el repositorio, incluido un `.env`;
- un log o salida de CI;
- una configuración compartida.

Antes de publicar ejecuta `scripts/check-no-secrets.sh`. El control muestra archivo y línea, pero no imprime el valor detectado.

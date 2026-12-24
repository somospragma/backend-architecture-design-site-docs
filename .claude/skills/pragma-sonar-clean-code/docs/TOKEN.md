# Tu token de Sonar: crearlo, guardarlo y cuidarlo

La skill consulta Sonar en tiempo real (issues, hotspots, Quality Gate, cobertura). Para eso necesita **tu propio token**. Este artefacto no trae ninguno y nadie debe compartirle el suyo. Sin token la skill sigue funcionando en modo degradado: solo corre el verificador estático offline y avisa que Sonar no se consultó.

Necesitas conexión a la red donde se publica Sonar (VPN si tu equipo la usa) y la URL HTTPS de tu servidor. Es la misma de `sonar.host.url` en tu pipeline. Este artefacto no la publica porque ese host es interno de cada organización.

## 1. Crea el token

1. Define la URL de tu servidor y entra a la página de seguridad de tu cuenta, `<SONARQUBE_URL>/account/security`:

   ```bash
   export SONARQUBE_URL="https://sonar.example.com"
   ```

   Reemplaza `https://sonar.example.com` por la URL real. No es un secreto, pero tampoco la subas a un repositorio público. Agrégala al perfil de tu shell para no repetirla.
2. En **Generate Tokens**, escribe un nombre. Sugerencia: `kiro-skill-<tu-usuario>`.
3. Elige tipo **User Token**.
4. Elige una expiración de **30 a 90 días**. Anota la fecha de renovación en tu calendario.
5. Pulsa **Generate** y copia el valor. Sonar lo muestra una sola vez.

La skill solo lee. Tu usuario debe poder ver el proyecto en Sonar; el token hereda tus permisos.

## 2. Guárdalo

Usa el script. Te pide el token sin mostrarlo, lo valida y lo guarda donde corresponde:

```bash
scripts/setup-token.sh
```

Para ver qué haría sin escribir nada: `scripts/setup-token.sh --dry-run`.

Si prefieres hacerlo a mano, elige **una** de estas opciones. La skill busca el token en este orden y usa el primero que encuentre: variable `SONARQUBE_TOKEN`, llavero, archivo con permisos 600.

### Opción A: llavero (recomendada)

macOS, Keychain. El comando pide la contraseña en la terminal, sin eco, y no deja el token en tu historial:

```bash
security add-generic-password -a "$USER" -s sonarqube-bancolombia -U -w
```

Lectura (la hace la skill):

```bash
security find-generic-password -s sonarqube-bancolombia -w
```

Linux con `secret-tool` (libsecret):

```bash
secret-tool store --label="SonarQube Bancolombia" service sonarqube-bancolombia
```

Windows con WSL o Git Bash: guarda el token como variable de usuario de Windows desde PowerShell (el valor lo escribes tú, no lo copies a un archivo):

```powershell
[Environment]::SetEnvironmentVariable('SONARQUBE_TOKEN', (Read-Host 'Token'), 'User')
```

La skill lo lee desde WSL o Git Bash con `powershell.exe`. Si usas el Administrador de credenciales de Windows, guarda ahí tu token, pero la skill todavía no lo lee de ese almacén; para que lo encuentre expórtalo como variable de usuario.

### Opción B: archivo con permisos 600

```bash
mkdir -p ~/.config/sonarqube-bancolombia
chmod 700 ~/.config/sonarqube-bancolombia
umask 077
printf 'Token de Sonar: '; read -r -s T; printf '\n'
printf '%s\n' "$T" > ~/.config/sonarqube-bancolombia/token; unset T
chmod 600 ~/.config/sonarqube-bancolombia/token
```

Los scripts rechazan el archivo si sus permisos son más abiertos que 600 (o 400) y te dicen cómo corregirlo.

### Opción C: variable de entorno en tu perfil de shell

Úsala solo si las otras no son posibles. Agrega a `~/.zshrc` o `~/.bashrc` de **tu máquina** (nunca a un repositorio de dotfiles público):

```bash
export SONARQUBE_TOKEN="<TU_TOKEN>"
```

Reemplaza el marcador por tu valor dentro de ese archivo, con un editor. No lo escribas en la línea de comandos: quedaría en el historial.

### URL y certificado

No hay URL por defecto: define `SONARQUBE_URL` con la URL HTTPS de tu servidor. Sin ella, las consultas live terminan con código `2`. Los scripts verifican siempre el certificado TLS. Si tu red usa una autoridad certificadora propia, apunta a su archivo PEM con `SONARQUBE_CA_BUNDLE=/ruta/ca.pem`. No existe una opción para desactivar la verificación.

## 3. Verifica

```bash
scripts/setup-token.sh --status
```

Debe decir de dónde sale el token y `El servidor acepta el token.` Sin el script, esta consulta equivale a `GET /api/authentication/validate`, que responde `{"valid":true}`:

```bash
printf 'header = "Authorization: Bearer %s"\n' "$SONARQUBE_TOKEN" |
  curl -sS -K - "$SONARQUBE_URL/api/authentication/validate"
```

Pasar el token por stdin a `curl -K -` evita que aparezca en la lista de procesos.

Una consulta completa a tu proyecto: `scripts/sonar-check.sh`.

## 4. Renueva o rota

1. Antes de que expire, genera un token nuevo en la misma página.
2. Ejecuta `scripts/setup-token.sh` y pega el nuevo. Reemplaza el anterior.
3. Revoca el token viejo en `<SONARQUBE_URL>/account/security` con **Revoke**.

## 5. Si se filtró

Actúa en este orden, sin esperar:

1. **Revócalo ya** en `<SONARQUBE_URL>/account/security`. Revocar es lo único que cierra el riesgo. Borrar el mensaje o el commit no basta.
2. Genera uno nuevo y guárdalo con `scripts/setup-token.sh`.
3. Si quedó en un commit, avisa al responsable del repositorio. Reescribir el historial no sustituye a la revocación.
4. Si lo pegaste en una conversación con un agente, trátalo como filtrado: revócalo.

## 6. Dónde NUNCA va el token

| No lo pongas en | Por qué |
|---|---|
| El repositorio, en ningún archivo | Queda en el historial para siempre |
| Un `.env` que se versiona | Es la fuga más común |
| Un prompt o chat con el agente | El texto puede registrarse o enviarse a terceros |
| Capturas de pantalla o grabaciones | Se comparten sin querer |
| Argumentos de línea de comandos | Aparecen en `ps` y en el historial. Los scripts no los aceptan |
| Configuración de MCP o de herramientas que se versione | Igual que el repositorio |
| Pipelines de CI con valor visible | En CI usa variables secretas del sistema de CI, no esta skill |

Antes de cada commit o publicación corre:

```bash
scripts/check-no-secrets.sh
```

Busca tokens de Sonar y asignaciones literales. Imprime archivo y línea, nunca el valor.

## Qué hace la skill con tu token

- Lo lee de tu entorno, llavero o archivo. Nunca lo imprime ni lo escribe en logs.
- Lo envía solo a la URL configurada en `SONARQUBE_URL`, con `Authorization: Bearer` sobre HTTPS.
- Solo hace consultas de lectura (`GET`).
- Si el agente necesita el token y no lo encuentra, te pide que lo configures tú. No te lo pide por el chat.

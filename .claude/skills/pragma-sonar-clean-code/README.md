# Pragma Sonar Clean Code

Skill para pragmáticos que crean o migran servicios Java y Angular/TypeScript y quieren prevenir deuda antes de validar en SonarQube.

**English summary.** AI-agent skill for Java and Angular/TypeScript projects. It combines dated quality-profile snapshots, an offline pre-check, and optional live SonarQube verification to target zero open issues or hotspots and 90–100% overall coverage.

## Instalación

Necesitas Bash 3.2 o superior, Python 3, `curl` y Git. La fuente oficial vive en `.claude/skills/pragma-sonar-clean-code` dentro del [Pragma Hub](https://github.com/somospragma/backend-architecture-design-site-docs).

Con un clon completo:

```bash
git clone https://github.com/somospragma/backend-architecture-design-site-docs
cd backend-architecture-design-site-docs/.claude/skills/pragma-sonar-clean-code
./scripts/install.sh --kiro
```

Si solo necesitas la skill, usa sparse checkout:

```bash
git clone --filter=blob:none --sparse https://github.com/somospragma/backend-architecture-design-site-docs
cd backend-architecture-design-site-docs
git sparse-checkout set .claude/skills/pragma-sonar-clean-code
cd .claude/skills/pragma-sonar-clean-code
./scripts/install.sh --kiro
```

Desde esa carpeta puedes instalar la skill en una o varias herramientas:

```bash
scripts/install.sh --kiro
scripts/install.sh --gemini
scripts/install.sh --gemini-cli
scripts/install.sh --claude
scripts/install.sh --copilot
```

También puedes instalar las integraciones principales de una vez:

```bash
scripts/install.sh --all
```

El instalador usa estas rutas:

| Herramienta | Opción | Instalación de usuario | Con `--project DIR` |
|---|---|---|---|
| Kiro | `--kiro` | `~/.kiro/skills/pragma-sonar-clean-code` | `DIR/.kiro/skills/pragma-sonar-clean-code` |
| Gemini / Antigravity | `--gemini` | `~/.gemini/config/skills/pragma-sonar-clean-code` | `DIR/.gemini/skills/pragma-sonar-clean-code` |
| Gemini CLI | `--gemini-cli` | `~/.gemini/skills/pragma-sonar-clean-code` | `DIR/.gemini/skills/pragma-sonar-clean-code` |
| Claude | `--claude` | `~/.claude/skills/pragma-sonar-clean-code` | `DIR/.claude/skills/pragma-sonar-clean-code` |
| GitHub Copilot | `--copilot` | `~/.copilot/skills/pragma-sonar-clean-code` | `DIR/.github/skills/pragma-sonar-clean-code` |

`--dry-run` muestra los destinos sin copiar. Si ya tienes una instalación, el script la mueve a `~/.pragma-sonar-clean-code/backups/` antes de instalar, fuera de los directorios donde los asistentes descubren skills.

## Uso rápido

Ejecuta los ejemplos desde la raíz de `pragma-sonar-clean-code`.

### Revisa un proyecto Java sin red

```bash
python3 scripts/verificar_umbrales.py --raiz examples/java/bueno --detalle
```

El comando termina con código `0`, muestra el perfil `PracticesIngSw` y cierra con `Resultado: sin errores estaticos (Sonar sigue siendo la fuente de verdad)`.

Para un proyecto Gradle con reporte JaCoCo, genera el informe y exige la meta de cobertura. Ejecuta los comandos desde la raíz de tu proyecto. `SKILL_DIR` apunta a la instalación de Kiro; cámbiala por la ruta de la tabla de instalación si usas otra herramienta:

```bash
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
./gradlew clean test jacocoMergedReport
python3 "$SKILL_DIR/scripts/verificar_umbrales.py" --raiz . --cobertura
```

El verificador marca como ERROR el uso de `.block(`, `.blockLast(`, `Thread.sleep(`, los atajos de TLS inseguro, `allowedOrigins("*")`, `catch (Throwable)` y los algoritmos débiles (`DES`, `3DES`, `RC4`, `MD5`, `SHA-1`, `ECB`). Marca como AVISO las heurísticas: CSRF desactivado, SQL concatenado, secretos literales y `new Random()`. La lista está en `profiles/<perfil>/profile.json` y lo que no detecta, en [docs/LIMITS.md](docs/LIMITS.md).
Con `--cobertura`, el verificador imprime la fecha del informe y avisa si el código fuente es más reciente que él.
La cobertura evaluada es la cobertura **general combinada de líneas y ramas**, con la fórmula de Sonar. El verificador termina con código `0` si no hay errores y la cobertura general está entre `90 %` y `100 %`. Termina con código `1` cuando esa cobertura es menor a `90 %`, aunque la cobertura de líneas sea igual o superior a `90 %`.

### Revisa Angular o TypeScript sin red

```bash
python3 scripts/verificar_umbrales.py --raiz examples/typescript/bueno --detalle
```

El comando termina con código `0`, muestra el perfil `Sonar way - IngSW` y aclara que el chequeo estático no sustituye a SonarQube. En un proyecto Angular, genera primero `coverage/lcov.info` con el comando de pruebas del proyecto y agrega `--cobertura`.

### Consulta el último análisis de SonarQube

Define la URL de tu servidor SonarQube, la misma que usa `sonar.host.url` en tu pipeline, y configura tu propio acceso con `scripts/setup-token.sh`. La skill no trae ninguna URL por defecto porque ese host es interno de cada organización. Después, entra al proyecto ya analizado por el pipeline y ejecuta:

```bash
export SONARQUBE_URL="https://sonar.example.com"
SKILL_DIR="$HOME/.kiro/skills/pragma-sonar-clean-code"
"$SKILL_DIR/scripts/setup-token.sh"
"$SKILL_DIR/scripts/sonar-check.sh"
"$SKILL_DIR/scripts/sonar-check.sh" my-project --pr 42
"$SKILL_DIR/scripts/quality-gate.sh" my-project --branch main
```

Reemplaza `https://sonar.example.com` por la URL de tu servidor y `my-project` por la clave de tu proyecto en SonarQube.
`sonar-check.sh` termina con código `0` solo cuando el Quality Gate está en `OK`, no hay issues ni hotspots por revisar y la cobertura general exigida está entre `90 %` y `100 %`. Sin credencial configurada, ejecuta solo la revisión offline y termina con código `3`. Si no alcanza el servidor, avisa «conecta la VPN» y termina con código `4`; un fallo de certificado TLS termina con `5` (usa `SONARQUBE_CA_BUNDLE`). La consulta live lee el último análisis que SonarQube ya recibió; no analiza cambios locales sin publicar.

## Configuración

### Variables y valores por defecto

| Opción | Por defecto | Qué hace |
|---|---|---|
| `SONARQUBE_URL` | sin valor | Define la URL HTTPS de tu servidor SonarQube, por ejemplo `https://sonar.example.com`. Es obligatoria para las consultas live: sin ella terminan con código `2`. Solo se acepta HTTPS. |
| `SONARQUBE_TOKEN` | sin valor | Da acceso de lectura con la credencial propia de la persona. Nunca la escribas en el repositorio, un argumento, un prompt o una captura. |
| `SONARQUBE_CA_BUNDLE` | sin valor | Apunta a un archivo PEM con la CA de la red. La validación TLS nunca se desactiva. |
| `SONARQUBE_KEYCHAIN_SERVICE` | `sonarqube-bancolombia` | Cambia el nombre del servicio usado en Keychain o `secret-tool`. |
| `SONARQUBE_TOKEN_FILE` | `~/.config/sonarqube-bancolombia/token` | Cambia el archivo local de respaldo. Debe tener permisos `600` o `400`. |
| `SONARQUBE_TIMEOUT` | `60` | Limita en segundos cada solicitud a SonarQube. |
| `SONARQUBE_PREFLIGHT_TIMEOUT` | `10` | Limita en segundos la comprobación previa de alcance. Si falla, el script avisa que hace falta la VPN y sale con `4`. |
| `SONAR_PROJECT_KEY` | `sonar-project.properties` o nombre de la raíz Git | Define la clave si la detección automática no coincide con SonarQube. |
| `SONAR_MIN_COVERAGE` | `90` | Exige la cobertura general de Sonar. No representa solo cobertura de líneas. |

Guarda la credencial con `scripts/setup-token.sh`. El script prefiere Keychain en macOS o `secret-tool` en Linux y usa un archivo con permisos `600` cuando no hay llavero. En Windows con WSL o Git Bash puede leer una variable de usuario creada desde PowerShell. Una variable de entorno de la sesión es el último recurso. Consulta la [guía de manejo seguro](docs/TOKEN.md) para crear, rotar y revocar tu acceso.

### Alcance del análisis

| Opción | Por defecto | Qué hace |
|---|---|---|
| `--raiz DIR` | directorio actual o raíz Git, según el script | Selecciona el proyecto local. |
| `--perfil ID[,ID]` | detección por extensión | Fuerza uno o varios perfiles en el verificador offline. |
| `--branch RAMA` | rama Git actual | Consulta una rama. No se combina con `--pr`. |
| `--pr N` | sin valor | Consulta un pull request y exige `new_coverage`. |
| `--min-coverage N` | `SONAR_MIN_COVERAGE` o `90` | Cambia la meta live para esa ejecución. |
| `--cobertura` | desactivado | Lee JaCoCo o lcov y valida la cobertura general combinada. |
| `--excluir GLOB` | sin patrones adicionales | Omite un patrón Ant; puedes repetir la opción. |
| `--solo-main` | desactivado | Omite archivos de prueba en la revisión offline. |
| `--no-leer-exclusiones` | desactivado | Ignora los valores literales de `sonar.exclusions`. |
| `--detalle` | desactivado | Imprime cada hallazgo offline. |
| `--listar-no-verificables` | desactivado | Lista las reglas que solo puede validar SonarQube. |
| `--max N` | `30` | Limita los issues y hotspots que se muestran, no los que se cuentan. |

Los snapshots incluidos son `PracticesIngSw` para Java, con 607 reglas, y `Sonar way - IngSW` para TypeScript, con 184 reglas, fechados el 2026-11-13. El perfil Java figura como `DEPRECATED` y no se conoce un sucesor confirmado. Los XML corporativos se incluyen con autorización confirmada para este aporte.

## Compatibilidad

- Disponible desde `0.1.0`, publicada como fuente dentro del repositorio del Pragma Hub.
- Las reglas obligatorias de Bancolombia y de seguridad se comprueban de forma offline desde `0.2.0`.
- Java con Gradle, Spring Boot, Spring WebFlux y reportes JaCoCo.
- Angular y TypeScript con reportes lcov.
- macOS, Linux y Windows mediante WSL o Git Bash.
- Kiro, Gemini / Antigravity, Gemini CLI, Claude y GitHub Copilot.
- Bash 3.2 o superior, Python 3 de biblioteca estándar y `curl` con TLS 1.2 o superior.

El verificador offline cubre solo una parte de cada perfil y puede producir falsos positivos o negativos. La consulta live de SonarQube es la autoridad para confirmar issues, hotspots, Quality Gate y cobertura del análisis publicado.

## Contribución

Lee [CONTRIBUTING.md](CONTRIBUTING.md). Propón los cambios con un pull request al [Pragma Hub](https://github.com/somospragma/backend-architecture-design-site-docs), siguiendo su [guía para aportar](https://somospragma.github.io/backend-architecture-design-site-docs/contribute/). Añade perfiles desde `profiles/_template/`; el descubrimiento, el índice y la validación básica no requieren editar scripts. Antes de proponer un cambio, ejecuta desde la raíz de la skill:

```bash
env -u SONARQUBE_TOKEN tests/run-tests.sh
scripts/check-no-secrets.sh
```

Ambos comandos deben terminar con código `0`.

Usa Conventional Commits y actualiza `CHANGELOG.md` cuando cambies comportamiento, perfiles o documentación. Reporta vulnerabilidades como indica [SECURITY.md](SECURITY.md), nunca en un issue público.

## Licencia

Apache-2.0. Consulta [LICENSE](LICENSE).

## Owners

`jhcaraba-pragma` mantiene el artefacto y responde por sus actualizaciones en el Pragma Hub.

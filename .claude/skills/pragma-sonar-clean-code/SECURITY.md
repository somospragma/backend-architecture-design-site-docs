# Seguridad

## Reportar un problema

Si encuentras un token, una credencial o una fuga de datos en este repositorio, o una falla que exponga el token de alguien, **no abras un issue público**. Avisa de forma privada a los owners del repositorio (ver el README).

## Si un token quedó expuesto

1. Revócalo de inmediato en `<SONARQUBE_URL>/account/security`, con la URL de tu servidor SonarQube.
2. Genera otro y guárdalo con `scripts/setup-token.sh`.
3. Avisa a los owners para limpiar el repositorio. Reescribir el historial no sustituye a la revocación.

Guía completa: [docs/TOKEN.md](docs/TOKEN.md).

## Diseño

- Los scripts no aceptan el token por argumento y no lo imprimen.
- El token viaja a `curl` por stdin, con `Authorization: Bearer` sobre HTTPS. La verificación TLS no se puede desactivar; para una CA propia existe `SONARQUBE_CA_BUNDLE`.
- El archivo de token se rechaza si sus permisos son más abiertos que 600.
- Las consultas son solo de lectura.
- `scripts/check-no-secrets.sh` imprime archivo y línea, nunca el valor.

# Qué NO cubre esta skill

Para que nadie dé por limpio lo que no se comprobó.

## Sonar solo ve lo que ya analizó

La consulta en vivo (`sonar-check.sh`) lee el último análisis de la rama o del PR que pidas. Si no subiste tus cambios y el pipeline no los analizó, Sonar responde con el estado anterior o con "sin análisis". Un resultado limpio significa "el último análisis está limpio", no "mi código local está limpio". Para el código local usa el verificador estático.

Consecuencias:

- Un PR recién abierto puede no tener análisis todavía.
- Si el nombre de la rama o la clave del proyecto no coinciden con los de Sonar, la API responde 404. La clave del proyecto se toma del argumento, de `SONAR_PROJECT_KEY`, `sonar-project.properties` o el nombre de la carpeta; confirma que es la de Sonar.
- La API de issues devuelve como máximo 10000 resultados; con más, el script avisa.

## El verificador estático no cubre todas las reglas

`verificar_umbrales.py` aproxima unas pocas decenas de reglas con expresiones regulares y conteo de llaves, no con el análisis semántico de Sonar. En la lectura del 2026-11-13 verifica 29 de las 607 reglas del perfil Java y 13 de las 184 del perfil TypeScript. El resto (reglas de `findsecbugs`, `findbugs`, `fb-contrib`, flujo de datos, nulos, recursos, inyecciones...) solo las detecta Sonar. El informe lo repite en cada ejecución y `--listar-no-verificables` muestra cuáles.

Además:

- Puede dar falsos positivos y falsos negativos (por ejemplo, funciones con parámetros desestructurados en TypeScript, o `if` sin llaves en la complejidad cognitiva).
- Las complejidades ciclomática y cognitiva son aproximadas. La cognitiva sale como AVISO.
- En TypeScript, los archivos de prueba (`*.spec.ts`, `*.test.ts`) solo se revisan en busca de credenciales literales y APIs prohibidas.
- En Java, en los archivos de prueba (`src/test`) las reglas de tamaño y complejidad (S138, S103, S104, S107, S1142, S1541, S1067, S134, S1448, S1820, S1200) salen como AVISO, no como ERROR. Siguen como ERROR las credenciales, las APIs prohibidas, los nombres de clase y de método de prueba (S3577, S3578).
- El verificador no lee `sonar.sources`, `sonar.tests` ni la configuración del pipeline. De `sonar.exclusions` solo lee los valores literales de `build.gradle`, `build.gradle.kts` y `sonar-project.properties` de la raíz (se ignoran los que usan variables como `${...}`) y trata los patrones relativos a la raíz. Si tu proyecto excluye rutas de otra forma, pásalas con `--excluir '<patrón>'`.
- Analiza todo `src/main` y `src/test` que encuentre, incluidos archivos generados o ignorados por git. No edites ese código solo para quitar un hallazgo del verificador: confirma primero en Sonar.
- Los AVISO no cambian el código de salida.

Un resultado "sin errores estáticos" reduce el riesgo antes de subir el código. No sustituye al análisis de Sonar.

## Requiere acceso a Sonar

- Hace falta estar en la red desde la que se alcanza el servidor (VPN si tu equipo la usa).
- Hace falta tu propio token ([TOKEN.md](TOKEN.md)). Sin él, modo degradado: solo verificador estático, y el script sale con 3 para que no se confunda con un resultado limpio.
- Los tokens expiran. Un 401 casi siempre significa token vencido o mal copiado.

## Otros límites

- La cobertura que mide `verificar_umbrales.py --cobertura` sale de los informes locales (JaCoCo o lcov). La que cuenta es la que Sonar recibe del pipeline.
- La mutación (PITest) depende de cómo la reporte tu pipeline; la skill no la calcula.
- Los perfiles son snapshots. Pueden haber cambiado en el servidor ([PROFILES.md](PROFILES.md)).
- El perfil Java figura DEPRECATED: puede haber otro perfil vigente que este snapshot no incluye.
- Solo hay perfiles para Java y TypeScript. Otros lenguajes: [ADD-A-PROFILE.md](ADD-A-PROFILE.md).
- El modo de autenticación es `Authorization: Bearer`. Si tu servidor lo rechaza con un token válido, repórtalo.

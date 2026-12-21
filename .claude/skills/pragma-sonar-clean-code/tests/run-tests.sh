#!/usr/bin/env bash
# Pruebas del artefacto. No necesitan token real ni red hacia Sonar: usan ejemplos locales y un
# servidor HTTPS falso en 127.0.0.1 (tests/mock_sonar.py) con un token de prueba ficticio.
#
# Uso:
#   tests/run-tests.sh
#   tests/run-tests.sh --hub /ruta/al/backend-architecture-design-site-docs
# Salida: PASS/FAIL por caso; codigo 0 solo si todos pasan.
set -uo pipefail

QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAIZ="$(cd "$QUI/.." && pwd)"
HUB=""
if [ "$#" -gt 0 ]; then
  if [ "$#" -ne 2 ] || [ "$1" != "--hub" ] || [ ! -d "$2" ]; then
    printf 'Uso: %s [--hub DIR]\n' "$0" >&2
    exit 2
  fi
  HUB="$(cd "$2" && pwd)"
fi
S="$RAIZ/scripts"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/pragma-sonar-tests.XXXXXX")"
PASS=0
FAIL=0
MOCK_PID=""
trap 'if [ -n "$MOCK_PID" ]; then kill "$MOCK_PID" 2>/dev/null; fi; rm -rf "$TMP"' EXIT

# Aislamiento: nunca se usan accesos ni llaveros reales del usuario.
unset SONARQUBE_TOKEN SONAR_TOKEN SONARQUBE_URL SONARQUBE_CA_BUNDLE SONAR_PROJECT_KEY SONAR_MIN_COVERAGE
unset GITHUB_TOKEN GH_TOKEN NPM_TOKEN NODE_AUTH_TOKEN AZURE_DEVOPS_EXT_PAT
export SONARQUBE_KEYCHAIN_SERVICE="prueba-inexistente-$$"
export SONARQUBE_TOKEN_FILE="$TMP/no-existe/token"
FAKE_TOKEN="fake-token-for-tests"

OUT=""
RC=0
# run NOMBRE ESPERADO comando...   (ESPERADO = codigo de salida)
run() {
  local nombre="$1" esperado="$2"
  shift 2
  OUT="$("$@" 2>&1)"
  RC=$?
  if [ "$RC" -eq "$esperado" ]; then
    PASS=$((PASS + 1)); printf 'PASS  %s (salida %s)\n' "$nombre" "$RC"
  else
    FAIL=$((FAIL + 1)); printf 'FAIL  %s (esperado %s, obtenido %s)\n' "$nombre" "$esperado" "$RC"
    printf '%s\n' "$OUT" | tail -n 15 | sed 's/^/      /'
  fi
}

# contiene NOMBRE TEXTO   (sobre $OUT)
contiene() {
  if printf '%s' "$OUT" | grep -qF -- "$2"; then
    PASS=$((PASS + 1)); printf 'PASS  %s\n' "$1"
  else
    FAIL=$((FAIL + 1)); printf 'FAIL  %s (no aparece: %s)\n' "$1" "$2"
  fi
}

no_contiene() {
  if printf '%s' "$OUT" | grep -qF -- "$2"; then
    FAIL=$((FAIL + 1)); printf 'FAIL  %s (aparece: %s)\n' "$1" "$2"
  else
    PASS=$((PASS + 1)); printf 'PASS  %s\n' "$1"
  fi
}

printf '== 1. Sintaxis ==\n'
for f in "$S"/*.sh "$S"/lib/common.sh "$QUI"/run-tests.sh; do
  run "bash -n $(basename "$f")" 0 bash -n "$f"
done
for f in "$S"/*.py "$S"/lib/*.py "$QUI"/mock_sonar.py; do
  run "py_compile $(basename "$f")" 0 python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$f"
done
if command -v shellcheck >/dev/null 2>&1; then
  run "shellcheck" 0 shellcheck -x "$S"/*.sh "$S"/lib/common.sh "$QUI"/run-tests.sh
else
  printf 'SKIP  shellcheck no esta instalado\n'
fi

printf '\n== 2. Fuente publicable y documentacion del Hub ==\n'
VALIDAR_DOCS="$TMP/validar_documentacion.py"
cat >"$VALIDAR_DOCS" <<'PY'
import hashlib
import os
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

raiz = Path(sys.argv[1]).resolve()
hub = Path(sys.argv[2]).resolve() if len(sys.argv) == 3 else None
slug = "sonar-clean-code-skill"
repositorio = "https://github.com/somospragma/backend-architecture-design-site-docs"
ruta_skill = ".claude/skills/pragma-sonar-clean-code"
owner = "jhcaraba-pragma"

readme = (raiz / "README.md").read_text(encoding="utf-8")
secciones = re.findall(r"^## (.+)$", readme, re.MULTILINE)
esperadas = ["Instalación", "Uso rápido", "Configuración", "Compatibilidad",
             "Contribución", "Licencia", "Owners"]
assert secciones == esperadas, "orden README: %r" % secciones
assert readme.startswith("# Pragma Sonar Clean Code\n\nSkill para"), "falta la frase inicial"
for texto in (repositorio, ruta_skill, "--kiro", "--gemini", "--claude", "--copilot",
              "SONARQUBE_URL", "SONARQUBE_TOKEN", "SONARQUBE_CA_BUNDLE",
              "cobertura general combinada", owner, "sparse checkout"):
    assert texto in readme, "README no contiene %s" % texto
for obsoleto in ("somospragma/pragma-sonar-clean-code", "somospragma/backend-chapter",
                 "TODO(publicación)", "responde HTTP 404"):
    assert obsoleto not in readme, "README conserva dato obsoleto: %s" % obsoleto
assert readme.rfind("## Owners") > readme.rfind("## Licencia"), "Owners no esta al final"

perfiles = (
    ("java-practicesingsw", "PracticesIngSw.xml", 607,
     "571da166dd505b140e60b485f75f91515270142358c64cf49d76a8e089861c64"),
    ("typescript-sonarway-ingsw", "Sonar_way_IngSW_ts.xml", 184,
     "e4804fe431209ad6ddec7d866c03ccc651fa6253ecbd8a41c11713a3de2b4088"),
)
for perfil, xml, reglas, huella in perfiles:
    ruta = raiz / "profiles" / perfil / xml
    assert len(ET.parse(ruta).getroot().findall(".//rule")) == reglas, "conteo invalido: %s" % xml
    assert hashlib.sha256(ruta.read_bytes()).hexdigest() == huella, "huella invalida: %s" % xml

for ejecutable in list((raiz / "scripts").glob("*.sh")) + list((raiz / "scripts").glob("*.py")):
    assert os.access(ejecutable, os.X_OK), "sin permiso ejecutable: %s" % ejecutable
assert os.access(raiz / "tests/run-tests.sh", os.X_OK), "run-tests.sh no es ejecutable"

nombres_excluidos = {
    "__pycache__", ".pytest_cache", ".mypy_cache", ".ruff_cache", ".cache",
    "node_modules", "build", "dist", "coverage", "out", "output", "outputs", "_workflow",
}
for ruta in raiz.rglob("*"):
    relativo = ruta.relative_to(raiz)
    assert not any(parte in nombres_excluidos for parte in relativo.parts), "ruta excluida: %s" % relativo
    assert not ruta.name.startswith(".validation"), "artefacto de validacion: %s" % relativo
    assert not ruta.name.endswith(".pyc"), "bytecode publicado: %s" % relativo
    assert ".bak-" not in ruta.name and not ruta.name.endswith(".bak"), "respaldo publicado: %s" % relativo
    partes = relativo.parts
    assert not (len(partes) >= 3 and partes[0] == "examples" and partes[2] == "malo"), \
        "ejemplo negativo publicado: %s" % relativo
assert not (raiz / ".claude/skills/document-project").exists(), "document-project quedo anidada"
# Guia de estilo del Hub: no se publican hosts internos de clientes. Se busca cualquier subdominio
# del dominio corporativo; la expresion no coincide con este mismo archivo por el escape.
host_interno = re.compile(r"[\w.-]+\.bancolombia\.com")
def sin_host_interno(base):
    for ruta in base.rglob("*"):
        if ruta.is_file() and ruta.suffix not in (".xml", ".pyc"):
            texto = ruta.read_text(encoding="utf-8", errors="ignore")
            assert not host_interno.search(texto), "host interno publicado en %s" % ruta
sin_host_interno(raiz)

if hub is None:
    raise SystemExit(0)

ficha = (hub / "src/content/artifacts" / (slug + ".md")).read_text(encoding="utf-8")
bloque_docs = re.search(r"(?ms)^docs:\n((?:  .*\n)+)", ficha)
assert bloque_docs and "mode: hosted" in bloque_docs.group(1), "docs.mode no es hosted"
assert not re.search(r"(?m)^  url:", bloque_docs.group(1)), "docs hosted conserva url"
assert ficha.count("repository: " + repositorio) == 1, "repository incorrecto"
assert ficha.count("owners: [" + owner + "]") == 1, "owner incorrecto"
assert ficha.count("origin: official") == 1 and ficha.count("license: Apache-2.0") == 1
assert "draft: false" in ficha and "lastReviewed: 2026-12-10" in ficha
assert "cd backend-architecture-design-site-docs/.claude/skills/pragma-sonar-clean-code" in ficha
assert "TODO" not in ficha, "la ficha contiene TODO"

taxonomia = (hub / "src/content/taxonomy.mjs").read_text(encoding="utf-8")
assert taxonomia.count("sonarqube: 'SonarQube'") == 1, "taxonomy sonarqube ausente o duplicada"

esperados = {
    "index.md", "quick-start.md", "guides/token-seguro.md", "guides/migracion-java.md",
    "guides/angular-typescript.md", "guides/actualizar-perfiles.md", "guides/agregar-perfil.md",
    "reference/cli.md", "reference/perfiles.md", "reference/quality-gate.md", "faq.md",
    "changelog.md",
}

def archivos_relativos(base):
    return {p.relative_to(base).as_posix() for p in base.rglob("*.md")}

def resolver_enlace(origen, destino):
    limpio = destino.split("#", 1)[0].split("?", 1)[0]
    if not limpio or limpio.startswith(("http://", "https://", "mailto:", "/")):
        return True
    base = (origen.parent / limpio).resolve()
    candidatos = [base]
    if destino.split("#", 1)[0].endswith("/"):
        candidatos.extend([Path(str(base) + ".md"), base / "index.md"])
    elif not base.suffix:
        candidatos.append(Path(str(base) + ".md"))
    return any(c.is_file() for c in candidatos)

for idioma in ("es", "en"):
    publicado = (hub / "src/content/docs/artifacts" / slug if idioma == "es"
                 else hub / "src/content/docs/en/artifacts" / slug)
    assert archivos_relativos(publicado) == esperados, "estructura Hub %s incompleta" % idioma
    textos = []
    for relativo in sorted(esperados):
        pagina = publicado / relativo
        texto = pagina.read_text(encoding="utf-8")
        textos.append(texto)
        frontmatter = re.match(r"(?s)^---\n(.*?)\n---\n", texto)
        assert frontmatter, "sin frontmatter: %s" % pagina
        fm = frontmatter.group(1)
        assert re.search(r"(?m)^title: .+", fm), "sin title: %s" % pagina
        assert re.search(r"(?m)^description: .+", fm), "sin description: %s" % pagina
        assert re.search(r"(?m)^sidebar:\n  order: \d+", fm), "sin sidebar.order: %s" % pagina
        for enlace in re.findall(r"\[[^\]]+\]\(([^)]+)\)", texto):
            assert resolver_enlace(pagina, enlace), "enlace roto %s -> %s" % (pagina, enlace)
    contenido = "\n".join(textos)
    assert repositorio in contenido and ruta_skill in contenido and owner in contenido
    for obsoleto in ("somospragma/pragma-sonar-clean-code", "somospragma/backend-chapter",
                     "TODO(publicación)", "returns HTTP 404", "responda HTTP 404"):
        assert obsoleto not in contenido, "docs %s conservan %s" % (idioma, obsoleto)

sin_host_interno(hub / "src/content/docs/artifacts" / slug)
sin_host_interno(hub / "src/content/docs/en/artifacts" / slug)
assert not host_interno.search(ficha)
skill_documentacion = hub / ".claude/skills/document-project/SKILL.md"
huella_documentacion = hashlib.sha256(skill_documentacion.read_bytes()).hexdigest()
assert huella_documentacion == "f3afff2fa22533d489d8a8abb1faf6014ee3e8726708a8aec3aee9a68029a9cd"
PY
if [ -n "$HUB" ]; then
  run "fuente, ficha y docs hosted completas" 0 python3 "$VALIDAR_DOCS" "$RAIZ" "$HUB"
else
  run "fuente publicable autonoma" 0 python3 "$VALIDAR_DOCS" "$RAIZ"
fi

printf '\n== 3. Verificador estatico sobre examples/ ==\n'
NEGATIVOS="$TMP/ejemplos-negativos"
python3 - "$NEGATIVOS" <<'PY'
import sys
from pathlib import Path

raiz = Path(sys.argv[1])
java = raiz / "java/src/main/java/ejemplo/ClienteMalo.java"
java.parent.mkdir(parents=True)
lineas = [
    "package ejemplo;",
    "",
    "public class ClienteMalo {",
    "    public String consultarSaldo(String cuenta) {",
    "        Object respuesta = reactor.core.publisher.Mono.just(\"ok\").block();",
    "        try {",
    "            Thread.sleep(1L);",
    "        } catch (InterruptedException exception) {",
    "            throw new IllegalStateException(exception);",
    "        }",
]
lineas.extend("        int valor%d = %d;" % (numero, numero) for numero in range(31))
lineas.extend([
    "        return cuenta + respuesta;",
    "    }",
    "}",
])
java.write_text("\n".join(lineas) + "\n", encoding="utf-8")

typescript = raiz / "typescript/src/servicio-malo.ts"
typescript.parent.mkdir(parents=True)
casos = "\n".join("      case 'C%d': return %d;" % (numero, numero) for numero in range(1, 12))
typescript.write_text(
    "export class ServicioMalo {\n"
    "  convertir(codigo: string): number {\n"
    "    switch (codigo) {\n" + casos + "\n"
    "      default: return 0;\n"
    "    }\n"
    "  }\n"
    "\n"
    "  mostrar(sanitizer: any, html: string): unknown {\n"
    "    return sanitizer.bypassSecurityTrustHtml(html);\n"
    "  }\n"
    "}\n",
    encoding="utf-8",
)
PY
V="$S/verificar_umbrales.py"
run "java bueno sin errores" 0 python3 "$V" --raiz "$RAIZ/examples/java/bueno"
run "java malo temporal con errores" 1 python3 "$V" --raiz "$NEGATIVOS/java" --detalle
contiene "java malo detecta Mono.block" "reactive_avoid_block"
contiene "java malo detecta Thread.sleep" "java_avoid_thread_sleep"
contiene "java malo detecta S138" "S138"
run "ts bueno sin errores" 0 python3 "$V" --raiz "$RAIZ/examples/typescript/bueno"
run "ts malo temporal con errores" 1 python3 "$V" --raiz "$NEGATIVOS/typescript" --detalle
contiene "ts malo detecta S6268" "S6268"
contiene "ts malo detecta S1479" "S1479"
# Reglas obligatorias de Bancolombia y de seguridad: un caso malo (cada clave debe aparecer) y uno bueno.
MANDATORIAS="$TMP/mandatorias"
python3 - "$MANDATORIAS" <<'PY'
import sys
from pathlib import Path
raiz = Path(sys.argv[1])
malo = raiz / "malo/src/main/java/ejemplo/Malo.java"
malo.parent.mkdir(parents=True)
malo.write_text("\n".join([
    "package ejemplo;",
    "public class Malo {",
    "    void a() throws Exception {",
    '        javax.crypto.Cipher.getInstance("DES/CBC/PKCS5Padding");',
    '        javax.crypto.Cipher.getInstance("DESede");',
    '        javax.crypto.Cipher.getInstance("AES/ECB/PKCS5Padding");',
    '        javax.crypto.Cipher.getInstance("AES");',
    '        javax.crypto.Cipher.getInstance("RC4");',
    '        java.security.MessageDigest.getInstance("MD5");',
    '        java.security.MessageDigest.getInstance("SHA-1");',
    '        registro.addMapping("/**").allowedOrigins("*");',
    "        try { x(); } catch (Throwable t) { throw new IllegalStateException(t); }",
    "        http.csrf().disable();",
    '        sentencia.executeQuery("SELECT * FROM t WHERE id = " + id);',
    "        Runtime.getRuntime().exec(comando);",
    '        String claveSecreta = "abc123";',
    "        Mono.just(1).block();",
    "        Flux.just(1).blockLast();",
    "        Thread.sleep(5L);",
    "        InsecureTrustManagerFactory.INSTANCE.toString();",
    "        new NoopHostnameVerifier();",
    "        TrustStrategy estrategia = (cadena, tipo) -> true;",
    "        X509TrustManager gestor = null;",
    "    }",
    "}",
]) + "\n", encoding="utf-8")
bueno = raiz / "bueno/src/main/java/ejemplo/Bueno.java"
bueno.parent.mkdir(parents=True)
bueno.write_text("\n".join([
    "package ejemplo;",
    "/** Evita Mono.block(), Thread.sleep(), allowedOrigins(\"*\") y getInstance(\"DES\") (solo comentario). */",
    "public class Bueno {",
    "    private static final Duration ESPERA = Duration.ofMillis(500);",
    "    // javax.crypto.Cipher.getInstance(\"AES/ECB/PKCS5Padding\") y MessageDigest.getInstance(\"MD5\")",
    "    void operar() throws Exception {",
    '        javax.crypto.Cipher.getInstance("AES/GCM/NoPadding");',
    '        java.security.MessageDigest.getInstance("SHA-256");',
    '        registro.addMapping("/**").allowedOrigins("https://app.ejemplo.com");',
    "        try { x(); } catch (Exception e) { throw new IllegalStateException(e); }",
    '        conexion.prepareStatement("SELECT * FROM t WHERE id = ?");',
    '        Mono.delay(ESPERA).then();',
    "    }",
    "}",
]) + "\n", encoding="utf-8")
ts_malo = raiz / "ts-malo/src/hash.ts"
ts_malo.parent.mkdir(parents=True)
ts_malo.write_text("import { createHash } from 'crypto';\n"
                   "export function huella(dato: string): string {\n"
                   "  try {\n    return createHash('md5').update(dato).digest('hex');\n"
                   "  } finally {\n    return 'x';\n  }\n}\n", encoding="utf-8")
ts_bueno = raiz / "ts-bueno/src/hash.ts"
ts_bueno.parent.mkdir(parents=True)
ts_bueno.write_text("import { createHash } from 'crypto';\n"
                    "// createHash('md5') solo en comentario\n"
                    "export function huella(dato: string): string {\n"
                    "  try {\n    return createHash('sha256').update(dato).digest('hex');\n"
                    "  } finally {\n    cerrar();\n  }\n}\n", encoding="utf-8")
PY
run "reglas mandatorias: java malo con errores" 1 python3 "$V" --raiz "$MANDATORIAS/malo" --detalle
for REGLA in reactive_avoid_block reactive_avoid_block_last java_avoid_thread_sleep \
  java_reactive_avoid_insecure_trust_manager_factory java_avoid_nooph_hostname_verifier_usage \
  java_avoid_trust_strategy_overriding java_avoid_x509_trust_manager DES_USAGE TDES_USAGE ECB_MODE \
  S5547 WEAK_MESSAGE_DIGEST_MD5 WEAK_MESSAGE_DIGEST_SHA1 PERMISSIVE_CORS S1181 \
  "[AVISO] SPRING_CSRF_PROTECTION_DISABLED" "[AVISO] SQL_INJECTION" "[AVISO] COMMAND_INJECTION" "[AVISO] S6418"; do
  contiene "reglas mandatorias: java malo detecta $REGLA" "$REGLA"
done
contiene "reglas mandatorias: ECB por defecto con AES sin modo (linea 7)" "L7    [ERROR] ECB_MODE"
run "reglas mandatorias: java bueno sin errores ni avisos (comentarios y literales sanos)" 0 python3 "$V" --raiz "$MANDATORIAS/bueno" --detalle
contiene "reglas mandatorias: java bueno 0 avisos" "ERRORES: 0 | AVISOS: 0"
run "reglas mandatorias: ts malo con avisos de S4790 y S1143" 0 python3 "$V" --raiz "$MANDATORIAS/ts-malo" --detalle
contiene "reglas mandatorias: ts malo detecta S4790" "[AVISO] S4790"
contiene "reglas mandatorias: ts malo detecta S1143" "[AVISO] S1143"
run "reglas mandatorias: ts bueno sin avisos" 0 python3 "$V" --raiz "$MANDATORIAS/ts-bueno" --detalle
contiene "reglas mandatorias: ts bueno 0 avisos" "ERRORES: 0 | AVISOS: 0"
python3 - "$MANDATORIAS" <<'PY'
import sys, pathlib
raiz = pathlib.Path(sys.argv[1])
j = raiz / "capitalizacion/src/main/java/ejemplo/Cap.java"
j.parent.mkdir(parents=True)
j.write_text("\n".join([
    "package ejemplo;",
    "public class Cap {",
    "    void a() throws Exception {",
    '        javax.crypto.Cipher.getInstance("des");',
    '        javax.crypto.Cipher.getInstance("Desede");',
    '        javax.crypto.Cipher.getInstance("aes/ecb/PKCS5Padding");',
    '        javax.crypto.Cipher.getInstance("aes");',
    '        javax.crypto.Cipher.getInstance("Rc4");',
    '        java.security.MessageDigest.getInstance("md5");',
    '        java.security.MessageDigest.getInstance("Sha-1");',
    "    }",
    "}",
]) + "\n", encoding="utf-8")
t = raiz / "ts-capitalizacion/src/hash.ts"
t.parent.mkdir(parents=True)
t.write_text("import { createHash } from 'crypto';\n"
             "export const a = (d: string) => createHash('MD5').update(d).digest('hex');\n"
             "export const b = (d: string) => createHash('Sha1').update(d).digest('hex');\n"
             "export const c = (d: string) => createHash('md5').update(d).digest('hex');\n", encoding="utf-8")
PY
run "capitalizacion: java con algoritmos debiles en minuscula/mixta falla" 1 python3 "$V" --raiz "$MANDATORIAS/capitalizacion" --detalle
for REGLA in "L4    [ERROR] DES_USAGE" "L5    [ERROR] TDES_USAGE" "L6    [ERROR] ECB_MODE" \
  "L7    [ERROR] ECB_MODE" "L8    [ERROR] S5547" "L9    [ERROR] WEAK_MESSAGE_DIGEST_MD5" \
  "L10   [ERROR] WEAK_MESSAGE_DIGEST_SHA1"; do
  contiene "capitalizacion: java detecta $REGLA" "$REGLA"
done
run "capitalizacion: ts con MD5/Sha1/md5 avisa" 0 python3 "$V" --raiz "$MANDATORIAS/ts-capitalizacion" --detalle
contiene "capitalizacion: ts MD5 (linea 2)" "L2    [AVISO] S4790"
contiene "capitalizacion: ts Sha1 (linea 3)" "L3    [AVISO] S4790"
contiene "capitalizacion: ts md5 (linea 4)" "L4    [AVISO] S4790"
run "verificador no deja __pycache__ en la skill" 0 test -z "$(find "$RAIZ" -name __pycache__ -print -quit)"
run "perfil desconocido" 2 python3 "$V" --raiz "$RAIZ/examples/java/bueno" --perfil no-existe
run "reporta reglas no verificables" 0 python3 "$V" --raiz "$RAIZ/examples/java/bueno" --listar-no-verificables
contiene "lista reglas sin chequeo" "SIN chequeo estatico"

python3 - "$TMP" <<'PY'
import os, sys
base = sys.argv[1]
def escribir(carpeta, imports, usos):
    d = os.path.join(base, carpeta, "src", "main", "java", "demo")
    os.makedirs(d)
    cuerpo = "package demo;\n\n" + "\n".join(imports) + "\n\npublic class Demo {\n"
    cuerpo += "    Object[] usar() {\n        return new Object[] {\n"
    cuerpo += ",\n".join("            " + u for u in usos)
    cuerpo += "\n        };\n    }\n}\n"
    with open(os.path.join(d, "Demo.java"), "w", encoding="utf-8") as f:
        f.write(cuerpo)
normales = ["import java.util.pkg%d.Tipo%d;" % (i, i) for i in range(17)]
estaticos = ["import static java.lang.Math.m%d;" % i for i in range(16)]
escribir("s3030-normales", normales, ["Tipo%d.class" % i for i in range(17)])
escribir("s3030-static", estaticos, ["m%d" % i for i in range(16)])
# B2: pruebas Java con un metodo @Test de 35 lineas, y un runner fuera de las exclusiones de Sonar.
d = os.path.join(base, "pruebas-java")
os.makedirs(os.path.join(d, "src", "test", "java", "demo"))
os.makedirs(os.path.join(d, "deployment", "acceptance-test", "src", "test", "java", "demo"))
cuerpo = "package demo;\n\npublic class LargoTest {\n    @Test\n    void deberiaFuncionar() {\n"
cuerpo += "".join("        int v%d = %d;\n" % (i, i) for i in range(30))
cuerpo += "    }\n}\n"
with open(os.path.join(d, "src", "test", "java", "demo", "LargoTest.java"), "w", encoding="utf-8") as f:
    f.write(cuerpo)
runner = "package demo;\n\npublic class TestParallel {\n    @Test\n    void corre() {\n    }\n}\n"
with open(os.path.join(d, "deployment", "acceptance-test", "src", "test", "java", "demo",
                       "TestParallel.java"), "w", encoding="utf-8") as f:
    f.write(runner)
with open(os.path.join(d, "build.gradle"), "w", encoding="utf-8") as f:
    f.write('sonarqube { properties { property "sonar.exclusions", "**/deployment/**,**/*.gradle" } }\n')
PY
run "S3030: 17 imports normales (sin static) no es error" 0 python3 "$V" --raiz "$TMP/s3030-normales" --detalle
no_contiene "S3030: imports normales no dan S3030" "imports static ("
run "S3030: 16 import static es error" 1 python3 "$V" --raiz "$TMP/s3030-static" --detalle
contiene "S3030: 16 import static da S3030" "16 imports static (max 15)"
run "Pruebas Java: @Test de 35 lineas en src/test no es ERROR (sin exclusiones)" 1 python3 "$V" --raiz "$TMP/pruebas-java" --no-leer-exclusiones --detalle
contiene "Pruebas Java: el metodo largo de prueba sale como AVISO S138" "[AVISO] S138"
no_contiene "Pruebas Java: el metodo largo de prueba no sale como ERROR S138" "[ERROR] S138"
contiene "Pruebas Java: TestParallel fuera de exclusiones da S3577" "S3577"
run "Pruebas Java: sonar.exclusions del proyecto omite deployment/" 0 python3 "$V" --raiz "$TMP/pruebas-java" --detalle
contiene "Pruebas Java: informa las exclusiones leidas" "**/deployment/**"
run "Pruebas Java: --excluir equivale a sonar.exclusions" 0 python3 "$V" --raiz "$TMP/pruebas-java" --no-leer-exclusiones --excluir '**/deployment/**'

COBERTURA_RAIZ="$TMP/cobertura-general"
python3 - "$COBERTURA_RAIZ" <<'PY'
import os
import sys
from pathlib import Path

raiz = Path(sys.argv[1])
fuente = raiz / "src/main/java/demo/Demo.java"
fuente.parent.mkdir(parents=True)
fuente.write_text("package demo;\n\npublic class Demo {\n    int valor() {\n        return 1;\n    }\n}\n", encoding="utf-8")
reporte = raiz / "build/reports/jacocoMergedReport/jacocoMergedReport.xml"
reporte.parent.mkdir(parents=True)
reporte.write_text(
    '<report name="demo"><counter type="LINE" missed="5" covered="95"/>'
    '<counter type="BRANCH" missed="15" covered="5"/></report>\n',
    encoding="utf-8",
)
PY
run "cobertura general bajo 90 falla aunque lineas sean 95" 1 python3 "$V" --raiz "$COBERTURA_RAIZ" --cobertura
contiene "cobertura informa lineas al 95" "'lineas': 95.0"
contiene "cobertura general combinada queda bajo 90" "Cobertura (formula de Sonar, lineas+ramas): 83.33%"
contiene "cobertura general baja se reporta como error" "ERROR: cobertura por debajo del minimo"
contiene "cobertura informa la fecha del informe" "Informe de cobertura: build/reports/jacocoMergedReport/jacocoMergedReport.xml"
no_contiene "cobertura: informe vigente no avisa antiguedad" "hay codigo fuente mas reciente"
touch -t 203001010000 "$COBERTURA_RAIZ/src/main/java/demo/Demo.java"
run "cobertura con informe anterior al codigo sigue calculando" 1 python3 "$V" --raiz "$COBERTURA_RAIZ" --cobertura
contiene "cobertura avisa informe desactualizado" "AVISO: hay codigo fuente mas reciente"

printf '\n== 4. Perfiles: diff, sync offline y extensibilidad ==\n'
XML="$RAIZ/profiles/java-practicesingsw/PracticesIngSw.xml"
run "diff contra si mismo" 0 "$S/sync-profiles.sh" --offline "$XML" "$XML"
python3 - "$XML" "$TMP/mod.xml" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"<key>S138</key>.*?</rule>", s)
s = s.replace(m.group(0), m.group(0).replace("<value>30</value>", "<value>40</value>", 1), 1)
m = re.search(r"<rule><repositoryKey>java</repositoryKey><key>S1192</key>.*?</rule>", s)
s = s.replace(m.group(0), "", 1)
s = s.replace("</rules>", "<rule><repositoryKey>java</repositoryKey><key>S9999</key><type>CODE_SMELL</type>"
              "<priority>MINOR</priority><parameters/></rule></rules>")
open(sys.argv[2], "w", encoding="utf-8").write(s)
PY
run "diff detecta cambios" 1 "$S/sync-profiles.sh" --offline "$XML" "$TMP/mod.xml"
contiene "detecta regla agregada" "java:S9999"
contiene "detecta regla quitada" "java:S1192"
contiene "detecta cambio de parametro" "'30' -> '40'"
run "index.json al dia" 0 python3 "$S/profile-diff.py" reindex
run "lista perfiles" 0 "$S/sync-profiles.sh" --list

EXT="$TMP/extensibilidad"
HASH_SCRIPTS_ANTES="$(python3 -c 'import hashlib,pathlib,sys; h=hashlib.sha256(); [h.update(p.read_bytes()) for p in sorted(pathlib.Path(sys.argv[1]).rglob("*")) if p.is_file() and "__pycache__" not in p.parts]; print(h.hexdigest())' "$S")"
python3 - "$RAIZ" "$EXT" <<'PY'
import json
import shutil
import sys
from pathlib import Path

raiz = Path(sys.argv[1])
ext = Path(sys.argv[2])
perfiles = ext / "profiles"
plantilla = raiz / "profiles/_template"
shutil.copytree(plantilla, perfiles / "_template")
destino = perfiles / "demo-generic"
shutil.copytree(plantilla, destino)
perfil = json.loads((destino / "profile.json").read_text(encoding="utf-8"))
perfil.update({
    "id": "demo-generic",
    "displayName": "Demo Generic",
    "sonarLanguage": "demo",
    "sonarProfile": "Demo Profile",
    "xml": "Demo.xml",
    "snapshotDate": "2026-11-13",
    "rulesCount": 0,
    "sha256": "",
    "source": {"type": "local", "endpoint": "offline", "note": "perfil sintetico de prueba"},
    "sourceExtensions": [".demo"],
    "excludeDirs": [".git"],
    "testPathMarkers": [],
    "testFileSuffixes": [],
    "analyzer": "generic",
    "forbidden": [],
    "coverage": {"min": 90, "max": 100, "format": "lcov", "report": "coverage/lcov.info",
                 "command": "generar cobertura"},
    "thresholdParams": [{"rule": "S104", "param": "maximum", "label": "lineas por archivo"}],
})
(destino / "profile.json").write_text(json.dumps(perfil, indent=2) + "\n", encoding="utf-8")
(destino / "Demo.xml").write_text(
    "<profile><name>Demo Profile</name><language>demo</language><rules>"
    "<rule><repositoryKey>demo</repositoryKey><key>S104</key><type>CODE_SMELL</type>"
    "<priority>MAJOR</priority><parameters><parameter><key>maximum</key><value>750</value>"
    "</parameter></parameters></rule></rules></profile>\n",
    encoding="utf-8",
)
(destino / "reference.md").write_text("# Demo Profile\n\nPerfil sintetico para la prueba.\n", encoding="utf-8")
proyecto = ext / "project/src"
proyecto.mkdir(parents=True)
(proyecto / "main.demo").write_text("linea\n", encoding="utf-8")
PY
run "perfil nuevo: refresh desde _template" 0 python3 "$S/profile-diff.py" --perfiles-dir "$EXT/profiles" refresh "$EXT/profiles/demo-generic" --fecha 2026-11-13 --apply
run "perfil nuevo: reindex sin editar scripts" 0 python3 "$S/profile-diff.py" --perfiles-dir "$EXT/profiles" reindex --apply
run "perfil nuevo: aparece en list" 0 python3 "$S/profile-diff.py" --perfiles-dir "$EXT/profiles" list
contiene "perfil nuevo: id descubierto" "demo-generic"
run "perfil nuevo: verificador lo descubre" 0 python3 "$V" --raiz "$EXT/project" --perfiles-dir "$EXT/profiles" --perfil demo-generic
contiene "perfil nuevo: informa alcance estatico" "Reglas con chequeo estatico"
HASH_SCRIPTS_DESPUES="$(python3 -c 'import hashlib,pathlib,sys; h=hashlib.sha256(); [h.update(p.read_bytes()) for p in sorted(pathlib.Path(sys.argv[1]).rglob("*")) if p.is_file() and "__pycache__" not in p.parts]; print(h.hexdigest())' "$S")"
run "perfil nuevo: scripts permanecen intactos" 0 test "$HASH_SCRIPTS_ANTES" = "$HASH_SCRIPTS_DESPUES"

printf '\n== 5. Secretos ==\n'
run "artefacto sin secretos" 0 "$S/check-no-secrets.sh"
mkdir -p "$TMP/falso"
# El valor falso se arma en tiempo de ejecucion para que este archivo no contenga el patron.
printf 'sonar.token=%s%s_%s\n' "sq" "u" "abcdefghijklmnopqrstuvwxyz0123456789" >"$TMP/falso/config.properties"
run "detecta token con prefijo de Sonar" 1 "$S/check-no-secrets.sh" "$TMP/falso"
contiene "reporta archivo y linea" "config.properties:1"
no_contiene "no imprime el valor" "abcdefghijklmnopqrstuvwxyz"
run "rechaza token por argumento (sonar-check)" 2 "$S/sonar-check.sh" --token=algo
run "rechaza token por argumento (setup)" 2 "$S/setup-token.sh" --token algo

printf '\n== 6. Token: orden de resolucion y modo degradado ==\n'
run "setup-token --dry-run" 0 "$S/setup-token.sh" --dry-run
no_contiene "dry-run no pide ni muestra token" "squ"
run "sin token: --status" 3 "$S/setup-token.sh" --status
run "sin token: sonar-check degradado" 3 "$S/sonar-check.sh" --raiz "$RAIZ/examples/java/bueno"
contiene "aviso de modo degradado" "MODO DEGRADADO"
run "sin token: degradado con errores" 1 "$S/sonar-check.sh" --raiz "$NEGATIVOS/java"
run "sin token: quality-gate" 3 "$S/quality-gate.sh" ProyectoX
run "sin token: sync-profiles" 3 "$S/sync-profiles.sh"
run "token sin SONARQUBE_URL: sonar-check exige la URL" 2 env SONARQUBE_TOKEN="$FAKE_TOKEN" "$S/sonar-check.sh" proy --branch main
contiene "indica que falta SONARQUBE_URL" "Falta SONARQUBE_URL"
run "token sin SONARQUBE_URL: quality-gate exige la URL" 2 env SONARQUBE_TOKEN="$FAKE_TOKEN" "$S/quality-gate.sh" proy
run "token sin SONARQUBE_URL: sync-profiles exige la URL" 2 env SONARQUBE_TOKEN="$FAKE_TOKEN" "$S/sync-profiles.sh"
run "servidor inalcanzable: sync-profiles sale con 4, no con 1" 4 env SONARQUBE_TOKEN="$FAKE_TOKEN" SONARQUBE_URL="https://127.0.0.1:9" SONARQUBE_TIMEOUT=5 "$S/sync-profiles.sh"
contiene "servidor inalcanzable: pide conectar la VPN" "conecta la VPN"
no_contiene "servidor inalcanzable: no afirma diferencias" "RESULTADO: hay diferencias"
run "SONARQUBE_URL sin https se rechaza" 2 env SONARQUBE_TOKEN="$FAKE_TOKEN" SONARQUBE_URL="http://sonar.example.com" "$S/sonar-check.sh" proy
run "setup-token --dry-run usa el marcador de URL" 0 "$S/setup-token.sh" --dry-run
contiene "dry-run no publica ningun host" "<SONARQUBE_URL>/account/security"
mkdir -p "$TMP/no-existe"
printf '%s\n' "$FAKE_TOKEN" >"$TMP/no-existe/token"
chmod 644 "$TMP/no-existe/token"
run "archivo con permisos 644 se rechaza" 3 "$S/setup-token.sh" --status
contiene "explica el chmod 600" "chmod 600"
chmod 600 "$TMP/no-existe/token"
run "archivo 600 se acepta (dry-run)" 0 "$S/setup-token.sh" --status --dry-run
contiene "indica la fuente archivo" "archivo ("
no_contiene "no imprime el token" "$FAKE_TOKEN"
rm -f "$TMP/no-existe/token"

printf '\n== 7. Contra servidor HTTPS falso (token de prueba ficticio) ==\n'
if command -v openssl >/dev/null 2>&1; then
  cat >"$TMP/openssl.cnf" <<CNF
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=localhost
[ext]
subjectAltName=DNS:localhost,IP:127.0.0.1
CNF
  openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/k.pem" -out "$TMP/c.pem" -days 1 -config "$TMP/openssl.cnf" >/dev/null 2>&1
fi
PUERTO="$(python3 -c "import socket; s=socket.socket(); s.bind(('127.0.0.1',0)); print(s.getsockname()[1]); s.close()")"
if [ -f "$TMP/c.pem" ]; then
  : >"$TMP/peticiones.log"
  cp "$RAIZ/profiles/typescript-sonarway-ingsw/Sonar_way_IngSW_ts.xml" "$TMP/backup.xml"
  python3 "$QUI/mock_sonar.py" "$TMP/c.pem" "$TMP/k.pem" "$PUERTO" "$TMP/peticiones.log" sucio "$TMP/backup.xml" &
  MOCK_PID=$!
  sleep 1
  export SONARQUBE_URL="https://localhost:$PUERTO/sonarqube"
  export SONARQUBE_CA_BUNDLE="$TMP/c.pem"
  export SONARQUBE_TOKEN="$FAKE_TOKEN"
  run "mock sucio: sonar-check falla" 1 "$S/sonar-check.sh" proy --branch feature/mi-rama --max 3
  contiene "reporta 1200 issues (paginacion real)" "Issues abiertas (code smells, bugs, vulnerabilidades): 1200"
  contiene "reporta hotspots" "Security hotspots por revisar: 2"
  contiene "reporta gate ERROR" "Quality Gate: ERROR"
  contiene "reporta cobertura insuficiente" "COBERTURA INSUFICIENTE"
  no_contiene "no imprime el token" "$FAKE_TOKEN"
  if grep -q 'branch=feature%2Fmi-rama' "$TMP/peticiones.log"; then PASS=$((PASS + 1)); printf 'PASS  la rama se codifica (feature%%2Fmi-rama)\n'; else FAIL=$((FAIL + 1)); printf 'FAIL  rama sin codificar\n'; fi
  if grep -q 'issues/search.*p=3' "$TMP/peticiones.log"; then PASS=$((PASS + 1)); printf 'PASS  se pidieron las 3 paginas de issues\n'; else FAIL=$((FAIL + 1)); printf 'FAIL  falta la pagina 3 de issues\n'; fi
  run "mock sucio: PR" 1 "$S/sonar-check.sh" proy --pr 42
  if grep -q 'pullRequest=42' "$TMP/peticiones.log"; then PASS=$((PASS + 1)); printf 'PASS  se usa pullRequest=42\n'; else FAIL=$((FAIL + 1)); printf 'FAIL  no se uso pullRequest\n'; fi
  run "mock sucio: quality-gate" 1 "$S/quality-gate.sh" proy --branch main
  contiene "muestra condiciones vivas" "Falla si coverage"
  SONARQUBE_TOKEN="otro-token-invalido" run "token invalido: 401" 2 "$S/sonar-check.sh" proy --branch main
  contiene "mensaje claro de 401" "HTTP 401"
  run "setup-token --status valida contra el servidor" 0 "$S/setup-token.sh" --status
  run "sync online: TS alineado y perfil de proyecto igual" 0 "$S/sync-profiles.sh" --profile typescript-sonarway-ingsw --project-key proy
  cp "$TMP/mod.xml" "$TMP/backup.xml"
  run "sync online: detecta diferencias del Java" 1 "$S/sync-profiles.sh" --profile java-practicesingsw --project-key proy
  contiene "propone cambios sin aplicar" "no se escribio nada"
  contiene "avisa perfil asignado distinto" "No se asume cual es el sucesor"
  kill "$MOCK_PID" 2>/dev/null; wait "$MOCK_PID" 2>/dev/null; MOCK_PID=""
  : >"$TMP/peticiones.log"
  python3 "$QUI/mock_sonar.py" "$TMP/c.pem" "$TMP/k.pem" "$PUERTO" "$TMP/peticiones.log" limpio &
  MOCK_PID=$!
  sleep 1
  run "mock limpio: sonar-check pasa" 0 "$S/sonar-check.sh" proy --branch main
  contiene "resultado limpio" "RESULTADO: LIMPIO"
  # TLS: el certificado del mock es autofirmado y sin CA bundle debe fallar con el codigo dedicado 5
  run "TLS sin CA bundle: sonar-check sale 5" 5 env -u SONARQUBE_CA_BUNDLE "$S/sonar-check.sh" proy --branch main
  contiene "TLS: remite a SONARQUBE_CA_BUNDLE" "SONARQUBE_CA_BUNDLE"
  contiene "TLS: no sugiere desactivar la verificacion" "No desactives la verificacion TLS"
  run "TLS sin CA bundle: quality-gate sale 5" 5 env -u SONARQUBE_CA_BUNDLE "$S/quality-gate.sh" proy
  run "TLS sin CA bundle: sync-profiles sale 5" 5 env -u SONARQUBE_CA_BUNDLE "$S/sync-profiles.sh"
  run "TLS sin CA bundle: setup-token --status sale 5" 5 env -u SONARQUBE_CA_BUNDLE "$S/setup-token.sh" --status
else
  printf 'SKIP  no hay openssl: no se prueba contra el servidor falso\n'
fi
unset SONARQUBE_URL SONARQUBE_CA_BUNDLE SONARQUBE_TOKEN

printf '\n== 7b. Servidor inalcanzable: aviso de VPN y codigo de salida 4 ==\n'
PUERTO_CERRADO="$(python3 -c "import socket; s=socket.socket(); s.bind(('127.0.0.1',0)); print(s.getsockname()[1]); s.close()")"
for SCRIPT in sonar-check.sh quality-gate.sh sync-profiles.sh; do
  if [ "$SCRIPT" = sync-profiles.sh ]; then ARG_PROY="--apply"; else ARG_PROY="proy"; fi
  run "sin red: $SCRIPT sale 4" 4 env SONARQUBE_URL="https://127.0.0.1:$PUERTO_CERRADO" SONARQUBE_TOKEN="$FAKE_TOKEN" "$S/$SCRIPT" "$ARG_PROY"
  contiene "sin red: $SCRIPT avisa de la VPN" "conecta la VPN"
  contiene "sin red: $SCRIPT nombra la URL configurada" "https://127.0.0.1:$PUERTO_CERRADO"
  no_contiene "sin red: $SCRIPT no imprime el token" "$FAKE_TOKEN"
done
run "sin red: setup-token --status sale 4" 4 env SONARQUBE_URL="https://127.0.0.1:$PUERTO_CERRADO" SONARQUBE_TOKEN="$FAKE_TOKEN" "$S/setup-token.sh" --status
contiene "sin red: setup-token avisa de la VPN" "conecta la VPN"
run "sin red: DNS inexistente sale 4" 4 env SONARQUBE_URL="https://sonar.invalid" SONARQUBE_TOKEN="$FAKE_TOKEN" "$S/sonar-check.sh" proy
python3 - "$PUERTO_CERRADO" <<'PY' &
import socket, sys, time
s = socket.socket(); s.bind(("127.0.0.1", int(sys.argv[1]))); s.listen(8)
time.sleep(20)
PY
COLGADO_PID=$!
sleep 1
run "sin red: timeout simulado sale 4 rapido" 4 env SONARQUBE_PREFLIGHT_TIMEOUT=2 SONARQUBE_URL="https://127.0.0.1:$PUERTO_CERRADO" SONARQUBE_TOKEN="$FAKE_TOKEN" "$S/sonar-check.sh" proy
contiene "timeout: avisa de la VPN" "conecta la VPN"
kill "$COLGADO_PID" 2>/dev/null; wait "$COLGADO_PID" 2>/dev/null || true

printf '\n== 8. Instalacion ==\n'
CASA="$TMP/casa"
mkdir -p "$CASA"
run "install --dry-run" 0 env HOME="$CASA" "$S/install.sh" --all --dry-run
run "install kiro" 0 env HOME="$CASA" "$S/install.sh" --kiro
run "SKILL.md instalado" 0 test -f "$CASA/.kiro/skills/pragma-sonar-clean-code/SKILL.md"
run "no copia .git ni respaldos" 0 test ! -e "$CASA/.kiro/skills/pragma-sonar-clean-code/.git"
run "no copia document-project" 0 test ! -e "$CASA/.kiro/skills/pragma-sonar-clean-code/.claude/skills/document-project"
run "no copia ejemplos negativos" 0 test ! -e "$CASA/.kiro/skills/pragma-sonar-clean-code/examples/java/malo"
run "no copia caches ni salidas" 0 test ! -e "$CASA/.kiro/skills/pragma-sonar-clean-code/node_modules"
run "install de nuevo respalda" 0 env HOME="$CASA" "$S/install.sh" --kiro
contiene "avisa del respaldo" ".bak-"
run "respaldo fuera del directorio de skills" 0 test -z "$(find "$CASA/.kiro/skills" -maxdepth 1 -name '*.bak-*' -print -quit)"
run "unica skill con ese name en el directorio de descubrimiento" 0 test "$(find "$CASA/.kiro/skills" -name SKILL.md | wc -l | tr -d ' ')" = "1"
run "el respaldo existe en ~/.pragma-sonar-clean-code/backups" 0 test -n "$(find "$CASA/.pragma-sonar-clean-code/backups" -maxdepth 1 -name '*.bak-*' -print -quit)"
run "install en proyecto" 0 "$S/install.sh" --claude --project "$TMP/casa"
run "SKILL.md en .claude/skills" 0 test -f "$CASA/.claude/skills/pragma-sonar-clean-code/SKILL.md"

printf '\nResumen: %d PASS, %d FAIL\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]

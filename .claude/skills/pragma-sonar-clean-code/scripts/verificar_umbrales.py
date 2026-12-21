#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Verificador estatico, dirigido por perfil, de umbrales de SonarQube (sin red, sin token).

- Solo libreria estandar de Python 3.
- Lee los perfiles de profiles/<id>/profile.json. Cada perfil apunta a su XML de Sonar y los
  umbrales (S138, S103, S104, S107, S1142, S1541, S3776, S1479...) se LEEN de ese XML.
  Si una regla no esta activa en el XML, su chequeo se omite.
- Auto-detecta que perfiles aplican al proyecto por la extension de los archivos fuente
  (.java -> Java, .ts -> TypeScript). Se puede forzar con --perfil.
- Es una APROXIMACION: parsea con llaves y expresiones regulares, no con el AST de Sonar.
  Un resultado limpio NO sustituye al analisis de Sonar. El informe lista cuantas reglas
  del perfil se verifican y cuantas NO (usa --listar-no-verificables para verlas).

Uso:
    python3 scripts/verificar_umbrales.py [--raiz RUTA] [--perfil ID[,ID]] [--detalle]
                                          [--solo-main] [--excluir GLOB] [--cobertura]
                                          [--json SALIDA] [--listar-no-verificables]
                                          [--perfiles-dir DIR] [--no-leer-exclusiones]

Pruebas y exclusiones (para no perseguir hallazgos que Sonar no reporta):
- En Java, las reglas de tamano y complejidad (S138, S103, S104, S107, S1142, S1541, S1067,
  S134, S1448, S1820, S1200) pasan a AVISO en archivos de prueba. Siguen como ERROR las
  credenciales, las APIs prohibidas y los nombres de prueba.
- Se leen las `sonar.exclusions` de build.gradle, build.gradle.kts o sonar-project.properties
  en la raiz (solo valores literales) y esos archivos no se analizan. Con --excluir GLOB
  (estilo Ant, repetible) se anaden patrones. --no-leer-exclusiones ignora las del proyecto.

Codigo de salida: 0 sin ERRORES; 1 si hay al menos un ERROR (o cobertura menor al minimo
con --cobertura); 2 error de uso. Los AVISO son heuristicos y no cuentan.
"""
import argparse
import json
import os
import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path

sys.dont_write_bytecode = True  # no dejar __pycache__ en la carpeta de la skill
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib"))
import perfiles as P  # noqa: E402

CTRL = re.compile(r"^(if|for|while|do|switch|try|catch|else|finally|synchronized)\b")
JAVA_LANG = {"String", "Object", "Integer", "Long", "Boolean", "Double", "Float", "Short", "Byte",
             "Character", "Math", "System", "Exception", "RuntimeException", "Override", "Void",
             "Class", "Iterable", "Comparable", "Number", "Thread", "Throwable", "Deprecated",
             "SuppressWarnings", "FunctionalInterface", "SafeVarargs", "StringBuilder", "Record",
             "Enum", "Error", "IllegalArgumentException", "IllegalStateException", "AutoCloseable"}
ANOT = re.compile(r"@\w+(?:\.\w+)*(?:\([^()]*(?:\([^()]*\)[^()]*)*\))?")
DECL_TIPO = re.compile(r"^(?:(?:public|private|protected|static|final|abstract|sealed|strictfp)\s+)*"
                       r"(class|interface|enum|record)\s+(\w+)")

JAVA_REGLAS = {"S103", "S104", "S138", "S107", "S1142", "S134", "S1541", "S1067", "S1448", "S1820",
               "S3030", "S1192", "S109", "S100", "S101", "S115", "S3577", "S3578", "S2208", "S1128",
               "S1200", "S3776"}
TS_REGLAS = {"S104", "S138", "S107", "S1541", "S1067", "S1479", "S100", "S101", "S117", "S2068",
             "S3776"}
GENERICO_REGLAS = {"S103", "S104"}
# Reglas de tamano y complejidad que, en archivos de prueba Java, se reportan como AVISO.
JAVA_PRUEBAS_COMO_AVISO = {"S138", "S103", "S104", "S107", "S1142", "S1541", "S1067", "S134",
                           "S1448", "S1820", "S1200"}


# ---------------------------------------------------------------- utilidades de texto
def limpiar(texto, plantillas=False, conservar=False):
    """Sustituye comentarios y literales por espacios/marcadores conservando los saltos de linea.

    Con conservar=True los literales se dejan tal cual (solo se quitan los comentarios).

    Devuelve (texto_limpio, literales) con literales = [(linea, contenido)].
    """
    salida, i, n = [], 0, len(texto)
    literales = []
    linea = 1
    comillas = "\"'`" if plantillas else "\"'"
    while i < n:
        c = texto[i]
        if texto.startswith("//", i):
            j = texto.find("\n", i)
            j = n if j < 0 else j
            salida.append(" " * (j - i))
            i = j
        elif texto.startswith("/*", i):
            j = texto.find("*/", i + 2)
            j = n if j < 0 else j + 2
            bloque = texto[i:j]
            salida.append(re.sub(r"[^\n]", " ", bloque))
            linea += bloque.count("\n")
            i = j
        elif not plantillas and texto.startswith('"""', i):
            j = texto.find('"""', i + 3)
            j = n if j < 0 else j + 3
            bloque = texto[i:j]
            literales.append((linea, bloque[3:-3]))
            salida.append('"' + (bloque[1:-1] if conservar else re.sub(r"[^\n]", "_", bloque[1:-1])) + '"')
            linea += bloque.count("\n")
            i = j
        elif c in comillas:
            j = i + 1
            multilinea = c == "`"
            while j < n and texto[j] != c and (multilinea or texto[j] != "\n"):
                j += 2 if texto[j] == "\\" else 1
            j = min(j + 1, n)
            interior = texto[i + 1:j - 1]
            if c != "'" or plantillas:
                literales.append((linea, interior))
            salida.append(c + (interior if conservar else re.sub(r"[^\n]", "_", interior)) + c
                          if j - i >= 2 else c)
            linea += interior.count("\n")
            i = j
        else:
            if c == "\n":
                linea += 1
            salida.append(c)
            i += 1
    return "".join(salida), literales


def numero_linea(texto, pos):
    return texto.count("\n", 0, pos) + 1


def enmascarar_anotaciones(texto):
    return ANOT.sub(lambda m: " " * len(m.group(0)), texto)


def sup(valor, tope):
    """True si hay tope (regla activa) y el valor lo supera."""
    return tope is not None and valor > tope


def contar_parametros(cab, desde=None):
    m = re.search(r"\((.*)\)", cab if desde is None else cab[desde:], re.S)
    if not m or not m.group(1).strip():
        return 0
    nivel, partes = 0, 0
    for ch in m.group(1):
        if ch in "<([{":
            nivel += 1
        elif ch in ">)]}":
            nivel -= 1
        elif ch == "," and nivel == 0:
            partes += 1
    return partes + 1


def contar_condicionales(texto, ts=False):
    base = len(re.findall(r"&&|\|\|", texto))
    patron = r"\?(?![.?:])" if ts else r"\?(?!\s*(?:extends|super|>|,))(?<!<\?)(?<!<)"
    tern = len(re.findall(patron, texto))
    return base + tern, tern


def complejidad_cognitiva(cuerpo):
    """Aproximacion de S3776 sobre el cuerpo limpio de un metodo/funcion."""
    total, nivel, pila, pend, parens, ultimo_op = 0, 0, [], False, 0, None
    patron = r"\belse\s+if\b|\belse\b|\b(?:if|for|while|switch|catch)\b|\?(?![.?:])|&&|\|\||[{}();]"
    for m in re.finditer(patron, cuerpo):
        tok = m.group(0)
        if tok in ("if", "for", "while", "switch", "catch"):
            total += 1 + nivel
            pend = True
        elif tok.startswith("else"):
            total += 1
            pend = True
        elif tok == "?":
            total += 1 + nivel
        elif tok in ("&&", "||"):
            if ultimo_op != tok:
                total += 1
            ultimo_op = tok
            continue
        elif tok == "{":
            pila.append(pend)
            nivel += 1 if pend else 0
            pend = False
        elif tok == "}":
            if pila and pila.pop():
                nivel -= 1
        elif tok == "(":
            parens += 1
        elif tok == ")":
            parens = max(0, parens - 1)
        elif tok == ";" and parens == 0:
            pend = False
        if tok in ("{", "}", ";"):
            ultimo_op = None
    return total


class Informe(object):
    def __init__(self):
        self.items = []

    def add(self, ruta, linea, regla, mensaje, nivel="ERROR"):
        self.items.append({"archivo": str(ruta), "linea": linea, "regla": regla,
                           "mensaje": mensaje, "nivel": nivel})


# ---------------------------------------------------------------- reglas prohibidas (profile.json)
def verificar_prohibidas(ruta, limpio, perfil, reglas, inf, con_literales=None):
    """Aplica `forbidden` de profile.json. Cada entrada admite dos campos opcionales:
    `text: true` busca en el codigo sin comentarios pero con el contenido de los literales
    (p. ej. Cipher.getInstance("DES")); `level: "AVISO"` marca una heuristica que puede dar falsos positivos.
    """
    for f in perfil.get("forbidden", []):
        if not reglas.activa(f["rule"]):
            continue
        base = con_literales if f.get("text") and con_literales is not None else limpio
        nivel = f.get("level", "ERROR")
        for m in re.finditer(f["regex"], base):
            inf.add(ruta, numero_linea(base, m.start()), f["rule"], f.get("message", "API prohibida"), nivel)
def reglas_prohibidas_activas(perfil, reglas):
    return {f["rule"] for f in perfil.get("forbidden", []) if reglas.activa(f["rule"])}


# ---------------------------------------------------------------- analizador Java
def umbrales_java(r):
    return {
        "S103": r.entero("S103", "maximumLineLength", 120), "S104": r.entero("S104", "Max", 750),
        "S138": r.entero("S138", "max", 30), "S107": r.entero("S107", "max", 4),
        "S107c": r.entero("S107", "constructorMax", 20), "S1142": r.entero("S1142", "max", 3),
        "S134": r.entero("S134", "max", 5), "S1541": r.entero("S1541", "Threshold", 10),
        "S3776": r.entero("S3776", "Threshold", 15), "S1067": r.entero("S1067", "max", 5),
        "S1448": r.entero("S1448", "maximumMethodThreshold", 35),
        "S1820": r.entero("S1820", "maximumFieldThreshold", 20), "S3030": r.entero("S3030", "threshold", 15),
        "S1192": r.entero("S1192", "threshold", 3), "S1200": r.entero("S1200", "max", 20),
        "S109": ({x.strip() for x in r.texto("S109", "Authorized numbers", "-1,0,1").split(",")}
                 if r.activa("S109") else None),
        "S100": r.texto("S100", "format", r"^[a-z][a-zA-Z0-9]+$"),
        "S101": r.texto("S101", "format", r"^[A-Z][a-zA-Z0-9]+$"),
        "S115": r.texto("S115", "format", r"^[A-Z][A-Z0-9_]*$"),
        "S3577": r.texto("S3577", "format", r"^[A-Z][a-zA-Z0-9]*(Test)$"),
        "S3578": r.texto("S3578", "format", r"^[a-z][a-zA-Z0-9]+$"),
        "S2208": True if r.activa("S2208") else None, "S1128": True if r.activa("S1128") else None,
    }


def analizar_estructura(limpio):
    """Recorre llaves y devuelve tipos y metodos con (ini, fin, cab, raw, cab_ini)."""
    pila, tipos, metodos = [], [], []
    ini = 0
    for pos, ch in enumerate(limpio):
        if ch == ";":
            ini = pos + 1
        elif ch == "{":
            raw = limpio[ini:pos]
            cab = enmascarar_anotaciones(raw).strip()
            if DECL_TIPO.match(cab):
                kind = "tipo"
            elif pila and pila[-1]["tipo"] == "tipo" and "(" in cab and not CTRL.match(cab) \
                    and "->" not in cab and not re.search(r"\bnew\b", cab):
                kind = "metodo"
            elif CTRL.match(cab):
                kind = "ctrl"
            else:
                kind = "otro"
            pila.append({"tipo": kind, "ini": pos, "cab": cab, "raw": raw, "cab_ini": ini})
            ini = pos + 1
        elif ch == "}":
            if pila:
                reg = pila.pop()
                reg["fin"] = pos
                if reg["tipo"] == "metodo":
                    metodos.append(reg)
                elif reg["tipo"] == "tipo":
                    tipos.append(reg)
            ini = pos + 1
    return tipos, metodos


def nombre_metodo(cab):
    m = re.search(r"(\w+)\s*\(", cab)
    return m.group(1) if m else "?"


def anidamiento_maximo(limpio, ini, fin):
    nivel = maximo = 0
    pila, previo = [], ini + 1
    for pos in range(ini + 1, fin):
        ch = limpio[pos]
        if ch == "{":
            cab = limpio[previo:pos].strip()
            es_ctrl = bool(CTRL.match(cab)) and not cab.startswith("else")
            pila.append(es_ctrl)
            nivel += es_ctrl
            maximo = max(maximo, nivel)
            previo = pos + 1
        elif ch == "}":
            if pila:
                nivel -= pila.pop()
            previo = pos + 1
        elif ch == ";":
            previo = pos + 1
    return maximo


def sentencias(limpio):
    ini = 0
    for m in re.finditer(r"[;{}]", limpio):
        yield numero_linea(limpio, ini), limpio[ini:m.start()]
        ini = m.end()


def verificar_java(ruta, texto, u, perfil, reglas, inf, es_test):
    lineas = texto.split("\n")
    if u["S103"] is not None:
        for i, ln in enumerate(lineas, 1):
            if len(ln) > u["S103"]:
                inf.add(ruta, i, "S103", "linea de %d caracteres (max %d)" % (len(ln), u["S103"]))
    if sup(len(lineas), u["S104"]):
        inf.add(ruta, len(lineas), "S104", "%d lineas (max %d)" % (len(lineas), u["S104"]))
    limpio, literales = limpiar(texto)
    verificar_prohibidas(ruta, limpio, perfil, reglas, inf, limpiar(texto, conservar=True)[0])
    verificar_imports(ruta, texto, limpio, u, inf)
    tipos, metodos = analizar_estructura(limpio)
    verificar_tipos(ruta, limpio, tipos, metodos, u, inf, es_test)
    for met in metodos:
        verificar_metodo(ruta, limpio, met, u, inf, es_test)
    for lin, txt in sentencias(limpio):
        total, tern = contar_condicionales(txt)
        if sup(total, u["S1067"]):
            inf.add(ruta, lin, "S1067", "%d operadores condicionales (max %d)" % (total, u["S1067"]))
        if tern > 1:
            inf.add(ruta, lin, "TERNARIO_ANIDADO", "%d ternarios en una sentencia" % tern, "AVISO")
    if not es_test:
        verificar_literales(ruta, literales, lineas, u, inf)
        verificar_magicos(ruta, limpio, u, inf)


def verificar_imports(ruta, texto, limpio, u, inf):
    estaticos = 0
    cuerpo = re.sub(r"^\s*(import|package)\b[^;]*;", "", limpio, flags=re.M)
    for m in re.finditer(r"^\s*import\s+(static\s+)?([\w.]+)(\.\*)?\s*;", limpio, re.M):
        nombre, comodin = m.group(2), m.group(3)
        linea = numero_linea(limpio, m.start())
        if m.group(1):
            estaticos += 1
        if comodin:
            if u["S2208"]:
                inf.add(ruta, linea, "S2208", "import comodin: %s.*" % nombre)
            continue
        simple = nombre.rsplit(".", 1)[-1]
        if u["S1128"] and not re.search(r"\b%s\b" % re.escape(simple), cuerpo) and \
                not re.search(r"\{@(link|code)\s+[\w.]*%s\b" % re.escape(simple), texto):
            inf.add(ruta, linea, "S1128", "import sin usar: %s" % nombre)
    if sup(estaticos, u["S3030"]):
        inf.add(ruta, 1, "S3030", "%d imports static (max %d)" % (estaticos, u["S3030"]))


def verificar_tipos(ruta, limpio, tipos, metodos, u, inf, es_test):
    for t in tipos:
        m = DECL_TIPO.match(t["cab"])
        nombre = m.group(2) if m else "?"
        linea = numero_linea(limpio, t["ini"])
        if m and u["S101"] and not re.fullmatch(u["S101"], nombre):
            inf.add(ruta, linea, "S101", "nombre de clase '%s' no cumple %s" % (nombre, u["S101"]))
        if es_test and m and m.group(1) == "class" and u["S3577"] and "static" not in t["cab"] and \
                "abstract" not in t["cab"] and not re.fullmatch(u["S3577"], nombre) and \
                re.search(r"@Test|@ParameterizedTest", limpio[t["ini"]:t["fin"]]):
            inf.add(ruta, linea, "S3577", "clase de test '%s' no cumple %s" % (nombre, u["S3577"]))
        cuerpo = limpio[t["ini"] + 1:t["fin"]]
        propios = [mt for mt in metodos if t["ini"] < mt["ini"] < t["fin"]]
        directos = [mt for mt in propios if not any(
            o is not t and t["ini"] < o["ini"] < mt["ini"] and mt["fin"] < o["fin"] for o in tipos)]
        if sup(len(directos), u["S1448"]):
            inf.add(ruta, linea, "S1448", "%d metodos en %s (max %d)" % (len(directos), nombre, u["S1448"]))
        campos = contar_campos(limpio, t)
        if sup(campos, u["S1820"]):
            inf.add(ruta, linea, "S1820", "%d campos en %s (max %d)" % (campos, nombre, u["S1820"]))
        if u["S115"]:
            verificar_constantes(ruta, limpio, t, cuerpo, u, inf)
        acoplamiento(ruta, limpio, t, nombre, linea, u, inf)


def verificar_constantes(ruta, limpio, t, cuerpo, u, inf):
    for cm in re.finditer(r"\bstatic\s+final\s+(?!class\b)[\w<>\[\], ?]+\s+(\w+)\s*(?:=|;)", cuerpo):
        nombre_const = cm.group(1)
        if not re.fullmatch(u["S115"], nombre_const) and nombre_const not in ("log", "serialVersionUID") \
                and not (nombre_const[0].islower() and "Logger" in cm.group(0)):
            inf.add(ruta, numero_linea(limpio, t["ini"] + 1 + cm.start()), "S115",
                    "constante '%s' no cumple %s" % (nombre_const, u["S115"]))


def contar_campos(limpio, t):
    cuerpo = limpio[t["ini"] + 1:t["fin"]]
    nivel, actual, campos = 0, "", 0
    for ch in cuerpo:
        if ch == "{":
            nivel += 1
            if nivel == 1:
                actual = ""
        elif ch == "}":
            nivel -= 1
            if nivel == 0:
                actual = ""
        elif nivel == 0:
            if ch == ";":
                sent = enmascarar_anotaciones(actual).strip()
                antes_igual = sent.split("=")[0]
                if sent and "(" not in antes_igual and not DECL_TIPO.match(sent):
                    campos += 1
                actual = ""
            else:
                actual += ch
    return campos


def acoplamiento(ruta, limpio, t, nombre, linea, u, inf):
    if u["S1200"] is None:
        return
    cuerpo = limpio[t["ini"]:t["fin"]]
    ids = set(re.findall(r"\b[A-Z][a-z0-9]\w*\b", cuerpo)) - JAVA_LANG
    ids.discard(nombre)
    if len(ids) > u["S1200"] and "class" in t["cab"]:
        inf.add(ruta, linea, "S1200", "~%d tipos referenciados en %s (max %d, aproximado)" %
                (len(ids), nombre, u["S1200"]), "AVISO")


def verificar_metodo(ruta, limpio, met, u, inf, es_test):
    nombre = nombre_metodo(met["cab"])
    masc = enmascarar_anotaciones(met["raw"])
    inicio = numero_linea(limpio, met["cab_ini"] + len(masc) - len(masc.lstrip()))
    largo = numero_linea(limpio, met["fin"]) - inicio + 1
    cuerpo = limpio[met["ini"] + 1:met["fin"]]
    if sup(largo, u["S138"]):
        inf.add(ruta, inicio, "S138", "metodo %s de %d lineas (max %d)" % (nombre, largo, u["S138"]))
    es_ctor = bool(re.match(r"^(?:public|private|protected)?\s*[A-Z]\w*\s*\(", met["cab"]))
    tope = u["S107c"] if es_ctor else u["S107"]
    nparams = contar_parametros(met["cab"])
    if sup(nparams, tope):
        inf.add(ruta, inicio, "S107", "metodo %s con %d parametros (max %d)" % (nombre, nparams, tope))
    retornos = len(re.findall(r"\breturn\b", cuerpo))
    if sup(retornos, u["S1142"]):
        inf.add(ruta, inicio, "S1142", "metodo %s con %d retornos (max %d)" % (nombre, retornos, u["S1142"]))
    if u["S134"] is not None:
        anid = anidamiento_maximo(limpio, met["ini"], met["fin"])
        if anid > u["S134"]:
            inf.add(ruta, inicio, "S134", "metodo %s con anidamiento %d (max %d)" % (nombre, anid, u["S134"]))
    ciclo = 1 + len(re.findall(r"\b(?:if|for|while|case|catch)\b|&&|\|\||\?(?!\s*(?:extends|super|>))", cuerpo))
    if sup(ciclo, u["S1541"]):
        inf.add(ruta, inicio, "S1541", "metodo %s con complejidad ciclomatica ~%d (max %d)" %
                (nombre, ciclo, u["S1541"]))
    if u["S3776"] is not None:
        cog = complejidad_cognitiva(cuerpo)
        if cog > u["S3776"]:
            inf.add(ruta, inicio, "S3776", "metodo %s con complejidad cognitiva ~%d (max %d, aproximado)" %
                    (nombre, cog, u["S3776"]), "AVISO")
    if not es_ctor and nombre != "?":
        es_caso_test = es_test and re.search(r"@(?:Test|ParameterizedTest)", met["raw"])
        if es_caso_test and u["S3578"] and not re.fullmatch(u["S3578"], nombre):
            inf.add(ruta, inicio, "S3578", "metodo de test '%s' no cumple %s" % (nombre, u["S3578"]))
        elif not es_caso_test and u["S100"] and not re.fullmatch(u["S100"], nombre):
            inf.add(ruta, inicio, "S100", "metodo '%s' no cumple %s" % (nombre, u["S100"]))


def verificar_literales(ruta, literales, lineas, u, inf):
    if u["S1192"] is None:
        return
    cuenta, primera = Counter(), {}
    for linea, valor in literales:
        if len(valor) >= 10 and not lineas[linea - 1].lstrip().startswith("@"):
            cuenta[valor] += 1
            primera.setdefault(valor, linea)
    for valor, veces in cuenta.items():
        if veces >= u["S1192"]:
            inf.add(ruta, primera[valor], "S1192", "literal repetido %d veces: \"%s\"" % (veces, valor[:40]))


def verificar_magicos(ruta, limpio, u, inf):
    if u["S109"] is None:
        return
    for i, ln in enumerate(limpio.split("\n"), 1):
        s = ln.strip()
        if not s or s.startswith("@") or "static final" in s or s.startswith("import ") or \
                s.startswith("case ") or "serialVersionUID" in s:
            continue
        for m in re.finditer(r"(?<![\w.\"$])-?\d+(?:\.\d+)?[LlFfDd]?(?![\w.\"])", s):
            valor = re.sub(r"[LlFfDd]$", "", m.group(0))
            if valor in u["S109"] or valor in ("0.0", "1.0", "-1.0"):
                continue
            es_enum = re.search(r"\benum\s+\w+", limpio) and re.match(r"[A-Z][A-Z0-9_]*\(", s)
            inf.add(ruta, i, "S109", "numero magico %s%s" % (m.group(0), " (argumento de constante enum)"
                                                              if es_enum else ""), "AVISO" if es_enum else "ERROR")


# ---------------------------------------------------------------- analizador TypeScript
RE_CLASE_TS = re.compile(r"(?:^|\s)(?:export\s+|default\s+|abstract\s+|declare\s+)*class\s+([\w$]+)")
RE_IFACE_TS = re.compile(r"(?:^|\s)(?:export\s+|declare\s+)*interface\s+([\w$]+)")
RE_FUNC_TS = re.compile(r"\bfunction\b\s*\*?\s*([\w$]+)?\s*(?:<[^()]*>)?\s*\(")
RE_FLECHA_TS = re.compile(r"(\((?:[^()]|\([^()]*\))*\)|[\w$]+)\s*(?::\s*[^=>]+?)?\s*=>\s*$", re.S)
RE_NOMBRE_FLECHA = re.compile(r"([\w$]+)\s*(?::[^=]+)?=\s*(?:async\s*)?(?:\(|[\w$]+\s*=>)")
RE_METODO_TS = re.compile(r"^(?:(?:public|private|protected|static|async|readonly|override|abstract|"
                          r"get|set|declare)\s+)*\*?\s*([\w$]+)\s*(?:<[^()]*>)?\s*\(")
CTRL_TS = re.compile(r"^(if|for|while|do|switch|try|catch|else|finally)\b")


def umbrales_ts(r):
    return {
        "S104": r.entero("S104", "maximum", 750), "S138": r.entero("S138", "max", 35),
        "S107": r.entero("S107", "maximumFunctionParameters", 7),
        "S1541": r.entero("S1541", "Threshold", 10), "S3776": r.entero("S3776", "threshold", 15),
        "S1067": r.entero("S1067", "max", 3), "S1479": r.entero("S1479", "maximum", 10),
        "S100": r.texto("S100", "format", r"^[_a-z][a-zA-Z0-9]*$"),
        "S101": r.texto("S101", "format", r"^[A-Z][a-zA-Z0-9]*$"),
        "S117": r.texto("S117", "format", r"^[_$A-Za-z][$A-Za-z0-9]*$|^[_$A-Z][_$A-Z0-9]+$"),
        "S2068": ([w.strip() for w in r.texto("S2068", "passwordWords", "password, pwd, passwd").split(",")
                   if w.strip()] if r.activa("S2068") else None),
    }


def estructura_ts(limpio):
    """Devuelve (clases, funciones, switches). Cada elemento: dict con nombre, ini, fin, cab, tipo."""
    pila, clases, funcs, switches = [], [], [], []
    ini = 0
    for pos, ch in enumerate(limpio):
        if ch == ";":
            ini = pos + 1
        elif ch == "{":
            cab = enmascarar_anotaciones(limpio[ini:pos]).strip()
            reg = clasificar_ts(cab, pila)
            reg.update({"ini": pos, "cab": cab, "cab_ini": ini})
            pila.append(reg)
            ini = pos + 1
        elif ch == "}":
            if pila:
                reg = pila.pop()
                reg["fin"] = pos
                if reg["tipo"] in ("clase", "interfaz"):
                    clases.append(reg)
                elif reg["tipo"] in ("func", "metodo", "flecha"):
                    funcs.append(reg)
                elif reg["tipo"] == "switch":
                    switches.append(reg)
            ini = pos + 1
    return clases, funcs, switches


def clasificar_ts(cab, pila):
    m = RE_CLASE_TS.search(cab)
    if m:
        return {"tipo": "clase", "nombre": m.group(1)}
    m = RE_IFACE_TS.search(cab)
    if m:
        return {"tipo": "interfaz", "nombre": m.group(1)}
    if CTRL_TS.match(cab):
        return {"tipo": "switch" if cab.startswith("switch") else "ctrl", "nombre": ""}
    m = RE_FUNC_TS.search(cab)
    if m and not cab.rstrip().endswith("=>"):
        return {"tipo": "func", "nombre": m.group(1) or "", "params": contar_parametros(cab, m.end() - 1)}
    m = RE_FLECHA_TS.search(cab)
    if m:
        nombre = RE_NOMBRE_FLECHA.search(cab)
        params = m.group(1)
        n = contar_parametros(params) if params.startswith("(") else 1
        return {"tipo": "flecha", "nombre": nombre.group(1) if nombre else "", "params": n}
    if pila and pila[-1]["tipo"] == "clase":
        m = RE_METODO_TS.match(cab)
        if m and "=" not in cab.split("(")[0] and m.group(1) not in ("if", "for", "while", "switch", "catch"):
            return {"tipo": "metodo", "nombre": m.group(1), "params": contar_parametros(cab, m.end() - 1)}
    return {"tipo": "otro", "nombre": ""}


def verificar_ts(ruta, texto, u, perfil, reglas, inf, es_test):
    lineas = texto.split("\n")
    if sup(len(lineas), u["S104"]):
        inf.add(ruta, len(lineas), "S104", "%d lineas (max %d)" % (len(lineas), u["S104"]))
    limpio, literales = limpiar(texto, plantillas=True)
    verificar_prohibidas(ruta, limpio, perfil, reglas, inf,
                         limpiar(texto, plantillas=True, conservar=True)[0])
    verificar_s2068_ts(ruta, lineas, u, inf)
    if es_test:
        return
    clases, funcs, switches = estructura_ts(limpio)
    for c in clases:
        if u["S101"] and not re.fullmatch(u["S101"], c["nombre"]):
            inf.add(ruta, numero_linea(limpio, c["ini"]), "S101",
                    "nombre de %s '%s' no cumple %s" % (c["tipo"], c["nombre"], u["S101"]))
    for f in funcs:
        verificar_funcion_ts(ruta, limpio, f, u, inf)
    for s in switches:
        n = contar_casos(limpio, s)
        if sup(n, u["S1479"]):
            inf.add(ruta, numero_linea(limpio, s["ini"]), "S1479", "switch con %d casos (max %d)" % (n, u["S1479"]))
    for lin, txt in sentencias(limpio):
        total, _ = contar_condicionales(txt, ts=True)
        if sup(total, u["S1067"]):
            inf.add(ruta, lin, "S1067", "%d operadores condicionales (max %d)" % (total, u["S1067"]))
    if u["S117"]:
        for m in re.finditer(r"\b(?:const|let|var)\s+([A-Za-z_$][\w$]*)", limpio):
            if not re.fullmatch(u["S117"], m.group(1)):
                inf.add(ruta, numero_linea(limpio, m.start()), "S117",
                        "variable '%s' no cumple %s" % (m.group(1), u["S117"]))


def verificar_funcion_ts(ruta, limpio, f, u, inf):
    nombre = f["nombre"] or "<anonima>"
    raw = limpio[f["cab_ini"]:f["ini"]]
    masc = enmascarar_anotaciones(raw)
    ini_pos = f["cab_ini"] + len(masc) - len(masc.lstrip())
    inicio = numero_linea(limpio, ini_pos)
    largo = numero_linea(limpio, f["fin"]) - inicio + 1
    cuerpo = limpio[f["ini"] + 1:f["fin"]]
    if sup(largo, u["S138"]):
        inf.add(ruta, inicio, "S138", "funcion %s de %d lineas (max %d)" % (nombre, largo, u["S138"]))
    if sup(f.get("params", 0), u["S107"]):
        inf.add(ruta, inicio, "S107", "funcion %s con %d parametros (max %d)" % (nombre, f["params"], u["S107"]))
    ciclo = 1 + len(re.findall(r"\b(?:if|for|while|case|catch)\b|&&|\|\||\?(?![.?:])", cuerpo))
    if sup(ciclo, u["S1541"]):
        inf.add(ruta, inicio, "S1541", "funcion %s con complejidad ciclomatica ~%d (max %d)" %
                (nombre, ciclo, u["S1541"]))
    if u["S3776"] is not None:
        cog = complejidad_cognitiva(cuerpo)
        if cog > u["S3776"]:
            inf.add(ruta, inicio, "S3776", "funcion %s con complejidad cognitiva ~%d (max %d, aproximado)" %
                    (nombre, cog, u["S3776"]), "AVISO")
    if f["tipo"] in ("func", "metodo") and f["nombre"] and f["nombre"] != "constructor" and u["S100"] \
            and not re.fullmatch(u["S100"], f["nombre"]):
        inf.add(ruta, inicio, "S100", "funcion '%s' no cumple %s" % (f["nombre"], u["S100"]))


def contar_casos(limpio, s):
    nivel, n = 0, 0
    cuerpo = limpio[s["ini"]:s["fin"] + 1]
    for m in re.finditer(r"[{}]|\bcase\b", cuerpo):
        if m.group(0) == "{":
            nivel += 1
        elif m.group(0) == "}":
            nivel -= 1
        elif nivel == 1:
            n += 1
    return n


def verificar_s2068_ts(ruta, lineas, u, inf):
    if not u["S2068"]:
        return
    palabras = "|".join(re.escape(w) for w in u["S2068"])
    rx = re.compile(r"[\w$]*(?:%s)[\w$]*\s*[:=]\s*(['\"`])(?!\1)[^'\"`]+\1" % palabras, re.I)
    for i, ln in enumerate(lineas, 1):
        if ln.lstrip().startswith(("//", "*", "/*")):
            continue
        if rx.search(ln):
            inf.add(ruta, i, "S2068", "posible credencial literal; revisa y mueve a configuracion segura "
                    "(heuristica, puede ser falso positivo)", "AVISO")


# ---------------------------------------------------------------- analizador generico
def umbrales_generico(r):
    return {"S103": r.entero("S103", "maximumLineLength", 120),
            "S104": r.entero("S104", "Max" if r.param("S104", "Max") is not None else "maximum", 750)}


def verificar_generico(ruta, texto, u, perfil, reglas, inf, es_test):
    lineas = texto.split("\n")
    if u["S103"] is not None:
        for i, ln in enumerate(lineas, 1):
            if len(ln) > u["S103"]:
                inf.add(ruta, i, "S103", "linea de %d caracteres (max %d)" % (len(ln), u["S103"]))
    if sup(len(lineas), u["S104"]):
        inf.add(ruta, len(lineas), "S104", "%d lineas (max %d)" % (len(lineas), u["S104"]))


ANALIZADORES = {
    "java": (umbrales_java, verificar_java, JAVA_REGLAS),
    "typescript": (umbrales_ts, verificar_ts, TS_REGLAS),
    "generic": (umbrales_generico, verificar_generico, GENERICO_REGLAS),
    "none": (lambda r: {}, lambda *a: None, set()),
}


# ---------------------------------------------------------------- cobertura
def leer_cobertura(raiz, perfil):
    """Devuelve (porcentaje_sonar, detalle) o (None, motivo)."""
    cfg = perfil.get("coverage") or {}
    ruta = Path(raiz) / cfg.get("report", "")
    if not cfg.get("report") or not ruta.is_file():
        return None, "no existe %s; genera el informe con: %s" % (cfg.get("report", "?"), cfg.get("command", "?"))
    if cfg.get("format") == "jacoco":
        raiz_xml = ET.parse(str(ruta)).getroot()
        c = {x.get("type"): (int(x.get("missed")), int(x.get("covered"))) for x in raiz_xml.findall("counter")}
        lineas_total = sum(c.get("LINE", (0, 0)))
        ramas_total = sum(c.get("BRANCH", (0, 0)))
        cubiertas = c.get("LINE", (0, 0))[1] + c.get("BRANCH", (0, 0))[1]
        total = lineas_total + ramas_total
        det = {"lineas": pct(c.get("LINE", (0, 0))[1], lineas_total),
               "ramas": pct(c.get("BRANCH", (0, 0))[1], ramas_total)}
        return pct(cubiertas, total), det
    if cfg.get("format") == "lcov":
        sumas = Counter()
        for ln in ruta.read_text(encoding="utf-8", errors="replace").splitlines():
            for k in ("LF", "LH", "BRF", "BRH"):
                if ln.startswith(k + ":"):
                    sumas[k] += int(ln.split(":", 1)[1])
        total = sumas["LF"] + sumas["BRF"]
        det = {"lineas": pct(sumas["LH"], sumas["LF"]), "ramas": pct(sumas["BRH"], sumas["BRF"])}
        return pct(sumas["LH"] + sumas["BRH"], total), det
    return None, "formato de cobertura no soportado: %s" % cfg.get("format")


def aviso_antiguedad(raiz, perfil):
    """Fecha del informe de cobertura y aviso si es anterior al codigo fuente mas reciente."""
    ruta = Path(raiz) / (perfil.get("coverage") or {}).get("report", "")
    fecha_informe = ruta.stat().st_mtime
    ultimo = max((r.stat().st_mtime for r, _ in archivos_del_perfil(raiz, perfil)), default=0)
    texto = "Informe de cobertura: %s (modificado el %s)" % (
        ruta.relative_to(raiz), datetime.fromtimestamp(fecha_informe).strftime("%Y-%m-%d %H:%M"))
    if ultimo > fecha_informe:
        texto += ("\n  AVISO: hay codigo fuente mas reciente (%s) que el informe; el porcentaje puede estar "
                  "desactualizado. Regeneralo con: %s" % (
                      datetime.fromtimestamp(ultimo).strftime("%Y-%m-%d %H:%M"),
                      (perfil.get("coverage") or {}).get("command", "?")))
    return texto
def pct(parte, total):
    return round(100.0 * parte / total, 2) if total else 0.0


# ---------------------------------------------------------------- recorrido de archivos
def glob_ant(patron):
    """Convierte un patron estilo Ant (**, *, ?) en una expresion regular sobre rutas con '/'."""
    patron = patron.strip().lstrip("./")
    out, i = "", 0
    while i < len(patron):
        if patron.startswith("**/", i):
            out += "(?:.*/)?"
            i += 3
        elif patron.startswith("**", i):
            out += ".*"
            i += 2
        elif patron[i] == "*":
            out += "[^/]*"
            i += 1
        elif patron[i] == "?":
            out += "[^/]"
            i += 1
        else:
            out += re.escape(patron[i])
            i += 1
    return re.compile("^" + out + "$")


def leer_exclusiones_sonar(raiz):
    """Lee los valores literales de sonar.exclusions de la raiz del proyecto (sin ejecutar nada)."""
    patrones = []
    for nombre in ("build.gradle", "build.gradle.kts", "sonar-project.properties"):
        ruta = Path(raiz) / nombre
        if not ruta.is_file():
            continue
        texto = ruta.read_text(encoding="utf-8", errors="replace")
        for m in re.finditer(r"""sonar\.exclusions["']?\s*[,=:(]?\s*["']?([^"'\n]+)""", texto):
            for pat in m.group(1).split(","):
                pat = pat.strip()
                if pat and "$" not in pat:
                    patrones.append(pat)
    return patrones


def excluido(rel, regexes):
    return any(r.match(rel.as_posix()) for r in regexes)


def es_test_archivo(rel, perfil):
    rel_slash = "/" + rel.as_posix()
    return any(m in rel_slash for m in perfil.get("testPathMarkers", [])) or \
        any(rel.name.endswith(s) for s in perfil.get("testFileSuffixes", []))


def archivos_del_perfil(raiz, perfil):
    excluidos = set(perfil.get("excludeDirs", []))
    exts = tuple(perfil.get("sourceExtensions", []))
    ignorar = tuple(perfil.get("ignoreFileSuffixes", []))
    for actual, dirs, files in os.walk(str(raiz)):
        dirs[:] = sorted(d for d in dirs if d not in excluidos and not d.startswith("."))
        for nombre in sorted(files):
            if not nombre.endswith(exts) or (ignorar and nombre.endswith(ignorar)):
                continue
            ruta = Path(actual) / nombre
            rel = ruta.relative_to(raiz)
            if perfil["analyzer"] == "java" and not ("src" in rel.parts and ("main" in rel.parts or "test" in rel.parts)):
                # En Java solo se analizan fuentes de Maven/Gradle (src/main, src/test).
                continue
            yield ruta, rel


def seleccionar_perfiles(todos, ids, raiz, dir_perfiles):
    if ids:
        elegidos = []
        for ident in ids:
            hallado = [p for p in todos if p["id"] == ident]
            if not hallado:
                raise P.ErrorPerfil("Perfil desconocido '%s'. Disponibles: %s" %
                                    (ident, ", ".join(p["id"] for p in todos)))
            elegidos.append(hallado[0])
        return elegidos
    elegidos = []
    for p in todos:
        try:
            next(archivos_del_perfil(raiz, p))
            elegidos.append(p)
        except StopIteration:
            continue
    return elegidos


def analizar_perfil(raiz, perfil, args, inf):
    xml = P.cargar_xml(args.xml if args.xml else P.ruta_xml(perfil))
    reglas = P.Reglas(xml)
    f_umbrales, f_verificar, base_reglas = ANALIZADORES.get(perfil["analyzer"], ANALIZADORES["none"])
    u = f_umbrales(reglas)
    verificables = (base_reglas & reglas.claves()) | reglas_prohibidas_activas(perfil, reglas)
    total = 0
    patrones = list(args.excluir or [])
    if not args.no_leer_exclusiones:
        patrones += leer_exclusiones_sonar(raiz)
    regexes = [glob_ant(x) for x in patrones]
    omitidos = 0
    for ruta, rel in archivos_del_perfil(raiz, perfil):
        es_test = es_test_archivo(rel, perfil)
        if (args.solo_main and es_test) or excluido(rel, regexes):
            omitidos += 1 if excluido(rel, regexes) else 0
            continue
        total += 1
        texto = ruta.read_text(encoding="utf-8", errors="replace")
        antes = len(inf.items)
        f_verificar(rel, texto, u, perfil, reglas, inf, es_test)
        if es_test and perfil["analyzer"] == "java":
            for x in inf.items[antes:]:
                if x["nivel"] == "ERROR" and x["regla"] in JAVA_PRUEBAS_COMO_AVISO:
                    x["nivel"] = "AVISO"
                    x["mensaje"] += " [prueba: Sonar no suele reportarlo; confirma en Sonar]"
    if patrones:
        print("Exclusiones aplicadas (%d patrones): %d archivos omitidos. Patrones: %s" %
              (len(patrones), omitidos, ", ".join(patrones)))
    return xml, reglas, u, verificables, total


def imprimir_perfil(perfil, xml, reglas, u, verificables, total, items, args):
    errores = [x for x in items if x["nivel"] == "ERROR"]
    avisos = [x for x in items if x["nivel"] != "ERROR"]
    print("\n=== Perfil %s: '%s' (%s), snapshot %s, %d reglas ===" % (
        perfil["id"], perfil.get("sonarProfile"), perfil.get("sonarLanguage"),
        perfil.get("snapshotDate", "?"), len(xml["rules"])))
    if perfil.get("deprecated"):
        print("AVISO: este perfil figura como DEPRECATED. Verifica el perfil asignado con sync-profiles.sh.")
    mostrados = {k: v for k, v in u.items() if v is not None and not isinstance(v, (set, bool, list))}
    print("Umbrales leidos del XML:", mostrados)
    print("Archivos analizados: %d | ERRORES: %d | AVISOS: %d" % (total, len(errores), len(avisos)))
    for (regla, nivel), n in sorted(Counter((x["regla"], x["nivel"]) for x in items).items()):
        print("  %-8s %-48s %d" % (nivel, regla, n))
    no_verif = sorted(set(reglas.claves()) - verificables)
    print("Cobertura de la verificacion estatica de este perfil:")
    print("  Reglas con chequeo estatico (aproximado): %d de %d (%.1f%%)" % (
        len(verificables), len(reglas.claves()), 100.0 * len(verificables) / max(1, len(reglas.claves()))))
    print("  Reglas SIN chequeo estatico: %d. Solo las detecta Sonar; no las des por cumplidas." % len(no_verif))
    if args.listar_no_verificables:
        print("  No verificables: " + ", ".join(no_verif))
    else:
        print("  (usa --listar-no-verificables para ver la lista)")
    if args.detalle:
        por_archivo = defaultdict(list)
        for x in items:
            por_archivo[x["archivo"]].append(x)
        for arch, lista in por_archivo.items():
            print("\n%s" % arch)
            for x in sorted(lista, key=lambda z: z["linea"]):
                print("  L%-4d [%s] %s: %s" % (x["linea"], x["nivel"], x["regla"], x["mensaje"]))


def principal():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--raiz", default=os.getcwd(), help="raiz del proyecto a analizar (por defecto el directorio actual)")
    ap.add_argument("--perfil", default=None, help="id(s) de perfil separados por coma (por defecto, auto-deteccion)")
    ap.add_argument("--perfiles-dir", default=None, help="carpeta profiles/ alternativa")
    ap.add_argument("--xml", default=None, help="XML alternativo (solo con un unico --perfil)")
    ap.add_argument("--solo-main", action="store_true", help="omite archivos de prueba")
    ap.add_argument("--excluir", action="append", default=[], metavar="GLOB",
                    help="patron estilo Ant a omitir (repetible), p. ej. '**/deployment/**'")
    ap.add_argument("--no-leer-exclusiones", action="store_true",
                    help="no lee sonar.exclusions de build.gradle ni sonar-project.properties")
    ap.add_argument("--cobertura", action="store_true", help="lee el informe de cobertura y exige el minimo del perfil")
    ap.add_argument("--detalle", action="store_true", help="imprime cada hallazgo")
    ap.add_argument("--listar-no-verificables", action="store_true", help="lista las reglas sin chequeo estatico")
    ap.add_argument("--json", default=None, help="guarda el informe en JSON")
    args = ap.parse_args()
    raiz = Path(args.raiz).resolve()
    if not raiz.is_dir():
        print("ERROR: no existe la raiz %s" % raiz, file=sys.stderr)
        return 2
    try:
        todos = P.descubrir(args.perfiles_dir)
        ids = [x.strip() for x in args.perfil.split(",")] if args.perfil else []
        if args.xml and len(ids) != 1:
            raise P.ErrorPerfil("--xml exige indicar exactamente un --perfil")
        elegidos = seleccionar_perfiles(todos, ids, raiz, args.perfiles_dir)
    except P.ErrorPerfil as exc:
        print("ERROR: %s" % exc, file=sys.stderr)
        return 2
    if not elegidos:
        print("No se detecto ningun perfil aplicable en %s. Perfiles disponibles: %s" %
              (raiz, ", ".join(p["id"] for p in todos)), file=sys.stderr)
        return 2
    print("Proyecto: %s" % raiz)
    resultado, hubo_error = {}, False
    for perfil in elegidos:
        inf = Informe()
        try:
            xml, reglas, u, verificables, total = analizar_perfil(raiz, perfil, args, inf)
        except P.ErrorPerfil as exc:
            print("ERROR: %s" % exc, file=sys.stderr)
            return 2
        imprimir_perfil(perfil, xml, reglas, u, verificables, total, inf.items, args)
        hubo_error = hubo_error or any(x["nivel"] == "ERROR" for x in inf.items)
        resultado[perfil["id"]] = {"archivos": total, "hallazgos": inf.items}
        if args.cobertura:
            valor, det = leer_cobertura(raiz, perfil)
            minimo = (perfil.get("coverage") or {}).get("min", 90)
            if valor is None:
                print("Cobertura: AVISO, %s" % det)
            else:
                print(aviso_antiguedad(raiz, perfil))
                print("Cobertura (formula de Sonar, lineas+ramas): %.2f%% | detalle %s | minimo %s%%" % (valor, det, minimo))
                if valor < minimo:
                    print("  ERROR: cobertura por debajo del minimo")
                    hubo_error = True
                resultado[perfil["id"]]["cobertura"] = {"sonar": valor, "detalle": det}
    if args.json:
        Path(args.json).write_text(json.dumps(resultado, indent=2, ensure_ascii=False), encoding="utf-8")
    print("\nResultado: %s" % ("CON ERRORES" if hubo_error else "sin errores estaticos (Sonar sigue siendo la fuente de verdad)"))
    return 1 if hubo_error else 0


if __name__ == "__main__":
    sys.exit(principal())

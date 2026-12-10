#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Biblioteca compartida: descubrimiento y lectura de perfiles de Sonar.

Solo usa la libreria estandar. La usan verificar_umbrales.py y profile-diff.py.
Un perfil es una carpeta profiles/<id>/ con profile.json y el XML exportado de Sonar.
"""
import hashlib
import json
import os
import xml.etree.ElementTree as ET

RAIZ_ARTEFACTO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DIR_PERFILES = os.path.join(RAIZ_ARTEFACTO, "profiles")


class ErrorPerfil(Exception):
    """Perfil mal formado o ausente."""


def leer_json(ruta):
    try:
        with open(ruta, encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError) as exc:
        raise ErrorPerfil("No se pudo leer %s: %s" % (ruta, exc))


def descubrir(dir_perfiles=None):
    """Devuelve la lista de perfiles (dict con '_dir') leyendo profiles/*/profile.json.

    Ignora las carpetas que empiezan con '_' (por ejemplo _template).
    """
    base = dir_perfiles or DIR_PERFILES
    perfiles = []
    if not os.path.isdir(base):
        raise ErrorPerfil("No existe la carpeta de perfiles: %s" % base)
    for nombre in sorted(os.listdir(base)):
        carpeta = os.path.join(base, nombre)
        ficha = os.path.join(carpeta, "profile.json")
        if nombre.startswith("_") or not os.path.isfile(ficha):
            continue
        datos = leer_json(ficha)
        datos["_dir"] = carpeta
        datos.setdefault("id", nombre)
        perfiles.append(datos)
    return perfiles


def comprobar_indice(perfiles, dir_perfiles=None):
    """Compara profiles/index.json con las carpetas. Devuelve lista de avisos."""
    base = dir_perfiles or DIR_PERFILES
    ruta = os.path.join(base, "index.json")
    if not os.path.isfile(ruta):
        return ["Falta profiles/index.json (genera con: profile-diff.py reindex --apply)"]
    indice = leer_json(ruta)
    en_indice = {p.get("id") for p in indice.get("profiles", [])}
    en_disco = {p["id"] for p in perfiles}
    avisos = []
    for falta in sorted(en_disco - en_indice):
        avisos.append("El perfil '%s' no esta en index.json (reindex --apply)" % falta)
    for sobra in sorted(en_indice - en_disco):
        avisos.append("index.json lista '%s' pero no existe su carpeta" % sobra)
    return avisos


def sha256(ruta):
    h = hashlib.sha256()
    with open(ruta, "rb") as fh:
        for bloque in iter(lambda: fh.read(65536), b""):
            h.update(bloque)
    return h.hexdigest()


def cargar_xml(ruta):
    """Lee un export de perfil de Sonar. Devuelve dict con name, language y rules.

    rules: {"repo:clave": {"repo","key","type","priority","params":{nombre: valor}}}
    """
    try:
        raiz = ET.parse(ruta).getroot()
    except (OSError, ET.ParseError) as exc:
        raise ErrorPerfil("XML invalido %s: %s" % (ruta, exc))
    reglas = {}
    for regla in raiz.iter("rule"):
        repo = regla.findtext("repositoryKey") or ""
        clave = regla.findtext("key") or ""
        reglas["%s:%s" % (repo, clave)] = {
            "repo": repo,
            "key": clave,
            "type": regla.findtext("type") or "",
            "priority": regla.findtext("priority") or "",
            "params": {(p.findtext("key") or ""): (p.findtext("value") or "")
                       for p in regla.iter("parameter")},
        }
    return {"name": raiz.findtext("name") or "", "language": raiz.findtext("language") or "",
            "rules": reglas}


class Reglas(object):
    """Acceso por clave simple (S138) a las reglas de un perfil."""

    def __init__(self, xml):
        self.xml = xml
        self._por_clave = {}
        for r in xml["rules"].values():
            self._por_clave.setdefault(r["key"], r)

    def activa(self, clave):
        return clave in self._por_clave

    def claves(self):
        return set(self._por_clave)

    def param(self, clave, nombre, defecto=None):
        regla = self._por_clave.get(clave)
        if regla is None:
            return None
        return regla["params"].get(nombre, defecto)

    def entero(self, clave, nombre, defecto):
        """Valor numerico del parametro; None si la regla no esta activa en el perfil."""
        if not self.activa(clave):
            return None
        try:
            return int(float(self.param(clave, nombre, defecto)))
        except (TypeError, ValueError):
            return int(defecto)

    def texto(self, clave, nombre, defecto):
        if not self.activa(clave):
            return None
        return self.param(clave, nombre, defecto)


def ruta_xml(perfil):
    return os.path.join(perfil["_dir"], perfil["xml"])


def umbrales_del_xml(perfil, reglas):
    """Resuelve profile.json:thresholdParams contra el XML. Devuelve lista de dicts."""
    salida = []
    for item in perfil.get("thresholdParams", []):
        valor = reglas.param(item["rule"], item["param"])
        salida.append({"rule": item["rule"], "param": item["param"], "label": item.get("label", ""),
                       "value": valor})
    return salida

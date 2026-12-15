#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Compara perfiles de Sonar (XML) y mantiene profile.json / index.json al dia.

Solo libreria estandar. No hace red ni usa tokens: sync-profiles.sh descarga el XML
y llama a este script.

Subcomandos:
  list                         Lista los perfiles descubiertos (TSV o JSON).
  diff VIEJO.xml NUEVO.xml     Reglas agregadas, quitadas y cambios de parametros/severidad.
  refresh DIR [--xml NUEVO]    Recalcula rulesCount, sha256 y umbrales de profile.json.
  reindex                      Regenera profiles/index.json desde las carpetas.

Codigos de salida: 0 sin diferencias, 1 con diferencias, 2 error de uso o de lectura.
"""
import argparse
import datetime
import json
import os
import shutil
import sys

sys.dont_write_bytecode = True  # no dejar __pycache__ en la carpeta de la skill
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib"))
import perfiles as P  # noqa: E402


def comparar(viejo, nuevo):
    """Devuelve un dict con agregadas, quitadas, parametros y severidad."""
    rv, rn = viejo["rules"], nuevo["rules"]
    agregadas = sorted(set(rn) - set(rv))
    quitadas = sorted(set(rv) - set(rn))
    params, severidad = [], []
    for clave in sorted(set(rv) & set(rn)):
        a, b = rv[clave], rn[clave]
        for nombre in sorted(set(a["params"]) | set(b["params"])):
            va, vb = a["params"].get(nombre), b["params"].get(nombre)
            if va != vb:
                params.append({"regla": clave, "parametro": nombre, "antes": va, "despues": vb})
        if (a["type"], a["priority"]) != (b["type"], b["priority"]):
            severidad.append({"regla": clave, "antes": "%s/%s" % (a["type"], a["priority"]),
                              "despues": "%s/%s" % (b["type"], b["priority"])})
    return {"agregadas": agregadas, "quitadas": quitadas, "parametros": params,
            "severidad": severidad,
            "nombre": [viejo["name"], nuevo["name"]] if viejo["name"] != nuevo["name"] else None,
            "lenguaje": [viejo["language"], nuevo["language"]]
            if viejo["language"] != nuevo["language"] else None}


def hay_diferencias(d):
    return bool(d["agregadas"] or d["quitadas"] or d["parametros"] or d["severidad"]
                or d["nombre"] or d["lenguaje"])


def imprimir_diff(d, viejo, nuevo, limite):
    print("Reglas: %d (antes) -> %d (ahora)" % (len(viejo["rules"]), len(nuevo["rules"])))
    if d["nombre"]:
        print("CAMBIO de nombre de perfil: %r -> %r" % tuple(d["nombre"]))
    if d["lenguaje"]:
        print("CAMBIO de lenguaje: %r -> %r" % tuple(d["lenguaje"]))
    secciones = (("Reglas agregadas", d["agregadas"], lambda x: x),
                 ("Reglas quitadas", d["quitadas"], lambda x: x),
                 ("Cambios de parametros", d["parametros"],
                  lambda x: "%s [%s]: %r -> %r" % (x["regla"], x["parametro"], x["antes"], x["despues"])),
                 ("Cambios de tipo/severidad", d["severidad"],
                  lambda x: "%s: %s -> %s" % (x["regla"], x["antes"], x["despues"])))
    for titulo, items, fmt in secciones:
        print("%s: %d" % (titulo, len(items)))
        for item in items[:limite]:
            print("  - " + fmt(item))
        if len(items) > limite:
            print("  ... y %d mas (usa --json o --limite)" % (len(items) - limite))
    if not hay_diferencias(d):
        print("Sin diferencias.")


def cmd_diff(args):
    try:
        viejo, nuevo = P.cargar_xml(args.viejo), P.cargar_xml(args.nuevo)
    except P.ErrorPerfil as exc:
        print("ERROR: %s" % exc, file=sys.stderr)
        return 2
    d = comparar(viejo, nuevo)
    if args.json:
        print(json.dumps(d, indent=2, ensure_ascii=False))
    else:
        imprimir_diff(d, viejo, nuevo, args.limite)
    return 1 if hay_diferencias(d) else 0


def cmd_list(args):
    try:
        perfiles = P.descubrir(args.perfiles_dir)
    except P.ErrorPerfil as exc:
        print("ERROR: %s" % exc, file=sys.stderr)
        return 2
    for aviso in P.comprobar_indice(perfiles, args.perfiles_dir):
        print("AVISO: %s" % aviso, file=sys.stderr)
    if args.json:
        print(json.dumps([{k: v for k, v in p.items() if k != "_dir"} for p in perfiles],
                         indent=2, ensure_ascii=False))
        return 0
    for p in perfiles:
        # TSV: id, carpeta, lenguaje en Sonar, nombre del perfil en Sonar, archivo XML
        print("\t".join([p["id"], p["_dir"], p.get("sonarLanguage", ""),
                         p.get("sonarProfile", ""), p.get("xml", "")]))
    return 0


def propuesta_profile(perfil, xml_ruta, fecha):
    """Calcula el profile.json propuesto a partir de un XML. No escribe nada."""
    xml = P.cargar_xml(xml_ruta)
    reglas = P.Reglas(xml)
    nuevo = {k: v for k, v in perfil.items() if k != "_dir"}
    nuevo["rulesCount"] = len(xml["rules"])
    nuevo["sha256"] = P.sha256(xml_ruta)
    nuevo["snapshotDate"] = fecha
    nuevo["thresholds"] = P.umbrales_del_xml(perfil, reglas)
    return nuevo


def cmd_refresh(args):
    try:
        perfiles = {p["id"]: p for p in P.descubrir(args.perfiles_dir)}
        perfil = perfiles.get(os.path.basename(os.path.normpath(args.dir))) \
            or next((p for p in perfiles.values()
                     if os.path.abspath(p["_dir"]) == os.path.abspath(args.dir)), None)
        if perfil is None:
            raise P.ErrorPerfil("No hay profile.json en %s" % args.dir)
        origen = args.xml or P.ruta_xml(perfil)
        fecha = args.fecha or datetime.date.today().isoformat()
        nuevo = propuesta_profile(perfil, origen, fecha)
    except P.ErrorPerfil as exc:
        print("ERROR: %s" % exc, file=sys.stderr)
        return 2
    anterior = {k: v for k, v in perfil.items() if k != "_dir"}
    cambios = [k for k in sorted(nuevo) if nuevo.get(k) != anterior.get(k)]
    if not cambios:
        print("profile.json de %s ya esta al dia." % perfil["id"])
        return 0
    print("Cambios propuestos en profiles/%s/profile.json:" % perfil["id"])
    for k in cambios:
        if k == "thresholds":
            print("  - thresholds (se recalculan desde el XML)")
        else:
            print("  - %s: %r -> %r" % (k, anterior.get(k), nuevo[k]))
    print("\nEntrada sugerida para CHANGELOG.md:\n  - %s: perfil '%s' (%s) actualizado el %s, %d reglas."
          % (fecha, perfil.get("sonarProfile"), perfil.get("sonarLanguage"), fecha, nuevo["rulesCount"]))
    if not args.apply:
        print("\nModo propuesta: no se escribio nada. Repite con --apply para aplicar.")
        return 1
    destino = P.ruta_xml(perfil)
    if args.xml and os.path.abspath(args.xml) != os.path.abspath(destino):
        shutil.copyfile(destino, destino + ".bak")
        shutil.copyfile(args.xml, destino)
        print("XML anterior respaldado en %s.bak (no lo publiques; borralo tras revisar)" % destino)
    with open(os.path.join(perfil["_dir"], "profile.json"), "w", encoding="utf-8") as fh:
        json.dump(nuevo, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    print("profile.json actualizado. Siguiente paso: python3 scripts/profile-diff.py reindex --apply")
    return 0


def cmd_reindex(args):
    try:
        perfiles = P.descubrir(args.perfiles_dir)
    except P.ErrorPerfil as exc:
        print("ERROR: %s" % exc, file=sys.stderr)
        return 2
    base = args.perfiles_dir or P.DIR_PERFILES
    indice = {
        "schema": 1,
        "server": "env:SONARQUBE_URL",
        "updatedAt": max([p.get("snapshotDate", "") for p in perfiles] or [""]),
        "profiles": [{
            "id": p["id"],
            "path": os.path.relpath(p["_dir"], os.path.dirname(os.path.abspath(base))).replace(os.sep, "/"),
            "sonarProfile": p.get("sonarProfile"),
            "sonarLanguage": p.get("sonarLanguage"),
            "snapshotDate": p.get("snapshotDate"),
            "rulesCount": p.get("rulesCount"),
            "deprecated": bool(p.get("deprecated", False)),
        } for p in perfiles],
    }
    texto = json.dumps(indice, indent=2, ensure_ascii=False) + "\n"
    ruta = os.path.join(base, "index.json")
    actual = open(ruta, encoding="utf-8").read() if os.path.isfile(ruta) else None
    if actual == texto:
        print("index.json ya esta al dia (%d perfiles)." % len(perfiles))
        return 0
    if not args.apply:
        print("index.json difiere de las carpetas. Repite con --apply para regenerarlo.")
        return 1
    with open(ruta, "w", encoding="utf-8") as fh:
        fh.write(texto)
    print("index.json regenerado con %d perfiles." % len(perfiles))
    return 0


def construir_parser():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--perfiles-dir", default=None, help="carpeta profiles/ (por defecto la del artefacto)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("list")
    s.add_argument("--json", action="store_true")
    s.set_defaults(fn=cmd_list)
    s = sub.add_parser("diff")
    s.add_argument("viejo")
    s.add_argument("nuevo")
    s.add_argument("--json", action="store_true")
    s.add_argument("--limite", type=int, default=40, help="maximo de lineas por seccion")
    s.set_defaults(fn=cmd_diff)
    s = sub.add_parser("refresh")
    s.add_argument("dir")
    s.add_argument("--xml", default=None, help="XML nuevo (por defecto el del perfil)")
    s.add_argument("--fecha", default=None, help="fecha del snapshot AAAA-MM-DD (por defecto hoy)")
    s.add_argument("--apply", action="store_true")
    s.set_defaults(fn=cmd_refresh)
    s = sub.add_parser("reindex")
    s.add_argument("--apply", action="store_true")
    s.set_defaults(fn=cmd_reindex)
    return ap


def principal():
    args = construir_parser().parse_args()
    return args.fn(args)


if __name__ == "__main__":
    sys.exit(principal())

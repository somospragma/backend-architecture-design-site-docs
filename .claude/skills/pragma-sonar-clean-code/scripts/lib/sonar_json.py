#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Resume respuestas JSON de la API de SonarQube. Solo libreria estandar.

Lo usan sonar-check.sh y quality-gate.sh. Lee archivos que ya descargo curl; nunca
recibe ni imprime credenciales. Subcomandos:
  paging FILE                    Imprime "total pageSize pageIndex".
  issues [--max N] FILE...       Resume issues; sale con 1 si hay alguna.
  hotspots [--max N] FILE...     Resume hotspots; sale con 1 si hay alguno.
  gate FILE                      Estado del Quality Gate; sale con 1 si no es OK.
  measures [--min N] [--scope pr|branch] FILE
                                 Metricas del componente; con --min exige cobertura >= N.
  gate-name FILE                 Nombre del gate asignado al proyecto.
  gate-conditions FILE           Condiciones de un Quality Gate (api/qualitygates/show).
  profile-check FILE LENGUAJE PERFIL  Compara el perfil asignado (api/qualityprofiles/search?project=)
                                 con el que trae el artefacto; sale con 1 si difiere, 3 si no hay.
  valid FILE                     Sale con 0 si api/authentication/validate dice valid=true.
  error FILE                     Imprime el mensaje de error de la API, si lo hay.
"""
import json
import sys
from collections import Counter

OPERADORES = {"GT": ">", "LT": "<", "EQ": "=", "NE": "!="}
ORDEN_SEV = {"BLOCKER": 0, "CRITICAL": 1, "MAJOR": 2, "MINOR": 3, "INFO": 4,
             "HIGH": 0, "MEDIUM": 2, "LOW": 3}
METRICAS = [("coverage", "Cobertura (%)"), ("line_coverage", "Cobertura de lineas (%)"),
            ("branch_coverage", "Cobertura de ramas (%)"), ("new_coverage", "Cobertura en codigo nuevo (%)"),
            ("bugs", "Bugs"), ("vulnerabilities", "Vulnerabilidades"), ("code_smells", "Code smells"),
            ("security_hotspots", "Security hotspots"), ("duplicated_lines_density", "Duplicacion (%)"),
            ("reliability_rating", "Rating de fiabilidad"), ("security_rating", "Rating de seguridad"),
            ("sqale_rating", "Rating de mantenibilidad")]
RATINGS = {"1.0": "A", "2.0": "B", "3.0": "C", "4.0": "D", "5.0": "E"}


def cargar(ruta):
    with open(ruta, encoding="utf-8") as fh:
        return json.load(fh)


def componente(c):
    """Quita el prefijo 'projectKey:' de la clave del componente."""
    return c.split(":", 1)[1] if ":" in c else c


def cmd_paging(args):
    paging = cargar(args[0]).get("paging", {})
    print(paging.get("total", 0), paging.get("pageSize", 0), paging.get("pageIndex", 1))
    return 0


def tomar_max(args):
    if args and args[0] == "--max":
        return int(args[1]), args[2:]
    return 30, args


def cmd_issues(args):
    maximo, archivos = tomar_max(args)
    items = []
    for f in archivos:
        items.extend(cargar(f).get("issues", []))
    print("Issues abiertas (code smells, bugs, vulnerabilidades): %d" % len(items))
    if not items:
        return 0
    por_tipo = Counter(i.get("type", "?") for i in items)
    por_sev = Counter(i.get("severity", "?") for i in items)
    print("  Por tipo:      " + ", ".join("%s=%d" % kv for kv in sorted(por_tipo.items())))
    print("  Por severidad: " + ", ".join("%s=%d" % kv for kv in sorted(por_sev.items(), key=lambda kv: ORDEN_SEV.get(kv[0], 9))))
    items.sort(key=lambda i: (ORDEN_SEV.get(i.get("severity"), 9), i.get("component", ""), i.get("line", 0)))
    for i in items[:maximo]:
        print("  [%s] %s %s:%s  %s" % (i.get("severity", "?"), i.get("rule", "?"),
                                       componente(i.get("component", "?")), i.get("line", "-"),
                                       (i.get("message", "") or "")[:110]))
    if len(items) > maximo:
        print("  ... y %d mas (sube --max o revisa el panel de Sonar)" % (len(items) - maximo))
    return 1


def cmd_hotspots(args):
    maximo, archivos = tomar_max(args)
    items = []
    for f in archivos:
        items.extend(cargar(f).get("hotspots", []))
    print("Security hotspots por revisar: %d" % len(items))
    if not items:
        return 0
    items.sort(key=lambda h: (ORDEN_SEV.get(h.get("vulnerabilityProbability"), 9), h.get("component", "")))
    for h in items[:maximo]:
        print("  [%s] %s %s:%s  %s" % (h.get("vulnerabilityProbability", "?"), h.get("securityCategory", "?"),
                                       componente(h.get("component", "?")), h.get("line", "-"),
                                       (h.get("message", "") or "")[:110]))
    if len(items) > maximo:
        print("  ... y %d mas" % (len(items) - maximo))
    return 1


def valor_condicion(c):
    return c.get("actualValue", "-")


def cmd_gate(args):
    estado = cargar(args[0]).get("projectStatus", {})
    status = estado.get("status", "NONE")
    print("Quality Gate: %s" % status)
    for c in estado.get("conditions", []):
        marca = "FALLA" if c.get("status") == "ERROR" else c.get("status", "?")
        print("  %-6s %-32s valor=%s %s %s" % (marca, c.get("metricKey", "?"), valor_condicion(c),
                                              OPERADORES.get(c.get("comparator"), c.get("comparator", "?")),
                                              c.get("errorThreshold", "?")))
    if status == "NONE":
        print("  (sin analisis: el proyecto/rama/PR no tiene un analisis reciente en Sonar)")
    return 0 if status == "OK" else 1


def valor_metrica(m):
    """Valor de una medida; para metricas new_* Sonar lo entrega en 'period'/'periods'."""
    if "value" in m:
        return m["value"]
    periodo = m.get("period") or (m.get("periods") or [{}])[0]
    return periodo.get("value") if periodo else None


def cmd_measures(args):
    minimo, ambito = None, "branch"
    while args and args[0] in ("--min", "--scope"):
        if args[0] == "--min":
            minimo = float(args[1])
        else:
            ambito = args[1]
        args = args[2:]
    medidas = {m["metric"]: valor_metrica(m) for m in cargar(args[0]).get("component", {}).get("measures", [])}
    print("Metricas del componente:")
    for clave, etiqueta in METRICAS:
        if clave in medidas and medidas[clave] is not None:
            valor = medidas[clave]
            if clave.endswith("_rating"):
                valor = RATINGS.get(valor, valor)
            print("  %-34s %s" % (etiqueta, valor))
    if minimo is None:
        return 0
    # PR: se exige la cobertura del codigo nuevo. Rama: la total y, si existe, la del codigo nuevo.
    exigidas = ["new_coverage"] if ambito == "pr" else ["coverage", "new_coverage"]
    fallo = False
    evaluadas = 0
    for clave in exigidas:
        valor = medidas.get(clave)
        if valor is None:
            continue
        evaluadas += 1
        if float(valor) < minimo:
            print("COBERTURA INSUFICIENTE: %s=%s%% < meta %s%%" % (clave, valor, minimo))
            fallo = True
        else:
            print("Cobertura %s=%s%% cumple la meta (>= %s%%)" % (clave, valor, minimo))
    if evaluadas == 0:
        print("COBERTURA SIN DATO: Sonar no recibio un informe de cobertura para este analisis.")
        return 1
    return 1 if fallo else 0


def cmd_gate_name(args):
    gate = cargar(args[0]).get("qualityGate", {})
    print(gate.get("name", ""))
    return 0


def cmd_gate_conditions(args):
    datos = cargar(args[0])
    print("Quality Gate '%s'" % datos.get("name", "?"))
    for c in datos.get("conditions", []):
        print("  Falla si %-32s %s %s" % (c.get("metric", "?"), OPERADORES.get(c.get("op"), c.get("op", "?")),
                                         c.get("error", "?")))
    if not datos.get("conditions"):
        print("  (sin condiciones)")
    return 0


def cmd_error(args):
    try:
        datos = cargar(args[0])
    except (OSError, ValueError):
        return 0
    for e in datos.get("errors", []):
        print(e.get("msg", ""))
    return 0


def cmd_valid(args):
    return 0 if cargar(args[0]).get("valid") is True else 1


def cmd_profile_check(args):
    ruta, lenguaje, esperado = args[0], args[1], args[2]
    perfiles = [p for p in cargar(ruta).get("profiles", []) if p.get("language") == lenguaje]
    if not perfiles:
        print("  El proyecto no tiene un perfil asignado para el lenguaje '%s'." % lenguaje)
        return 3
    rc = 0
    for p in perfiles:
        print("  Perfil asignado en Sonar (%s): '%s' | default=%s | reglas activas=%s | reglas deprecated activas=%s | "
              "reglas actualizadas=%s" % (lenguaje, p.get("name"), p.get("isDefault"), p.get("activeRuleCount", "?"),
                                          p.get("activeDeprecatedRuleCount", "n/d"), p.get("rulesUpdatedAt", "n/d")))
        if p.get("parentName"):
            print("    hereda de: '%s'" % p["parentName"])
        if p.get("name") != esperado:
            print("  AVISO: el artefacto trae '%s' pero el proyecto usa '%s'. No se asume cual es el sucesor: "
                  "revisa el perfil en Sonar y agrega o actualiza el perfil (docs/ADD-A-PROFILE.md)." %
                  (esperado, p.get("name")))
            rc = 1
    return rc


COMANDOS = {"valid": cmd_valid, "profile-check": cmd_profile_check, "paging": cmd_paging, "issues": cmd_issues, "hotspots": cmd_hotspots, "gate": cmd_gate,
            "measures": cmd_measures, "gate-name": cmd_gate_name, "gate-conditions": cmd_gate_conditions,
            "error": cmd_error}


def principal():
    if len(sys.argv) < 3 or sys.argv[1] not in COMANDOS:
        print(__doc__, file=sys.stderr)
        return 2
    try:
        return COMANDOS[sys.argv[1]](sys.argv[2:])
    except (OSError, ValueError, KeyError, IndexError) as exc:
        print("ERROR leyendo la respuesta de Sonar: %s" % exc, file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(principal())

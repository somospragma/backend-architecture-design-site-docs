#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Servidor HTTPS falso que imita la API de SonarQube para probar los scripts sin red real.

Uso: mock_sonar.py CERT KEY PUERTO LOG MODO [XML_BACKUP]
  MODO: "sucio" (issues, hotspots, gate fallido) o "limpio" (todo en cero).
Acepta solo la cabecera "Authorization: Bearer" con el valor de PRUEBA ficticio
fake-token-for-tests (no es un token real). Registra cada peticion (ruta y consulta,
sin cabeceras) en LOG.
"""
import json
import ssl
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

CERT, KEY, PUERTO, LOG, MODO = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
XML_BACKUP = sys.argv[6] if len(sys.argv) > 6 else None
TOKEN_PRUEBA = "fake-token-for-tests"
TOTAL_ISSUES = 1200 if MODO == "sucio" else 0
TOTAL_HOT = 2 if MODO == "sucio" else 0


def issues(p, ps):
    desde = (p - 1) * ps
    n = max(0, min(ps, TOTAL_ISSUES - desde))
    return {"paging": {"pageIndex": p, "pageSize": ps, "total": TOTAL_ISSUES},
            "issues": [{"rule": "java:S138", "severity": "MAJOR", "type": "CODE_SMELL",
                        "component": "proy:src/Clase%d.java" % (desde + i), "line": i + 1,
                        "message": "Metodo muy largo"} for i in range(n)]}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def responder(self, codigo, cuerpo, tipo="application/json"):
        datos = cuerpo.encode("utf-8") if isinstance(cuerpo, str) else cuerpo
        self.send_response(codigo)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(datos)))
        self.end_headers()
        self.wfile.write(datos)

    def do_GET(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        with open(LOG, "a", encoding="utf-8") as fh:
            fh.write("%s?%s\n" % (url.path, url.query))
        if url.path.endswith("/api/system/status"):  # publico, como en SonarQube real
            return self.responder(200, '{"status":"UP"}')
        if self.headers.get("Authorization") != "Bearer " + TOKEN_PRUEBA:
            return self.responder(401, json.dumps({"errors": [{"msg": "Insufficient privileges"}]}))
        ruta = url.path.replace("/sonarqube", "", 1)
        sucio = MODO == "sucio"
        if ruta == "/api/authentication/validate":
            return self.responder(200, '{"valid":true}')
        if ruta == "/api/issues/search":
            return self.responder(200, json.dumps(issues(int(q.get("p", 1)), int(q.get("ps", 100)))))
        if ruta == "/api/hotspots/search":
            hs = [{"vulnerabilityProbability": "HIGH", "securityCategory": "weak-cryptography",
                   "component": "proy:src/A.java", "line": 3, "message": "Revisa el algoritmo"}] * TOTAL_HOT
            return self.responder(200, json.dumps({"paging": {"pageIndex": 1, "pageSize": 500, "total": TOTAL_HOT},
                                                   "hotspots": hs}))
        if ruta == "/api/qualitygates/project_status":
            cond = [{"status": "ERROR" if sucio else "OK", "metricKey": "coverage", "comparator": "LT",
                     "errorThreshold": "70", "actualValue": "50" if sucio else "95"}]
            return self.responder(200, json.dumps({"projectStatus": {"status": "ERROR" if sucio else "OK",
                                                                    "conditions": cond}}))
        if ruta == "/api/measures/component":
            cob = "50.0" if sucio else "96.5"
            medidas = [{"metric": "coverage", "value": cob}, {"metric": "bugs", "value": str(TOTAL_ISSUES)}]
            return self.responder(200, json.dumps({"component": {"measures": medidas}}))
        if ruta == "/api/qualitygates/get_by_project":
            return self.responder(200, '{"qualityGate":{"name":"Gate de prueba","default":true}}')
        if ruta == "/api/qualitygates/show":
            return self.responder(200, json.dumps({"name": q.get("name"), "conditions": [
                {"metric": "coverage", "op": "LT", "error": "70"}]}))
        if ruta == "/api/qualityprofiles/backup" and XML_BACKUP:
            return self.responder(200, open(XML_BACKUP, "rb").read(), "text/xml")
        if ruta == "/api/qualityprofiles/search":
            return self.responder(200, json.dumps({"profiles": [
                {"name": "PerfilDistinto", "language": "java", "isDefault": False, "activeRuleCount": 10},
                {"name": "Sonar way - IngSW", "language": "ts", "isDefault": True, "activeRuleCount": 184}]}))
        return self.responder(404, '{"errors":[{"msg":"no existe"}]}')


def main():
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(CERT, KEY)
    servidor = HTTPServer(("127.0.0.1", PUERTO), Handler)
    servidor.socket = ctx.wrap_socket(servidor.socket, server_side=True)
    servidor.serve_forever()


if __name__ == "__main__":
    main()

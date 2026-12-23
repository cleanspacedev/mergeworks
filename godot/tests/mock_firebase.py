#!/usr/bin/env python3
"""A stand-in for the Google services the game uses, for the tests only.   mock_firebase.py PORT DATA.json
Rules that matter are enforced: a write must name its fields, and writes are logged.
POST /_ctl {"mode": "ok|down|slow|denied", "docs": {...}} changes how it behaves; GET /_log shows the writes."""
import json, re, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, unquote, urlparse

S = {"mode": "ok", "docs": json.load(open(sys.argv[2])) if len(sys.argv) > 2 else {}, "log": [], "good": "old-refresh-token", "uid": "OldPlayer1", "signups": 0}


def enc(v):
    if isinstance(v, bool): return {"booleanValue": v}
    if isinstance(v, int): return {"integerValue": str(v)}
    if isinstance(v, float): return {"doubleValue": v}
    if v is None: return {"nullValue": None}
    if isinstance(v, list): return {"arrayValue": {"values": [enc(x) for x in v]} if v else {}}
    if isinstance(v, dict): return {"mapValue": {"fields": {k: enc(x) for k, x in v.items()}}}
    if re.match(r"^\d{4}-\d\d-\d\dT.*Z$", v): return {"timestampValue": v}
    return {"stringValue": v}


def dec(v):
    k, x = next(iter(v.items()))
    return int(x) if k == "integerValue" else x


class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def out(self, code, o):
        b = json.dumps(o).encode(); self.send_response(code); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)

    def handle_any(self, method):
        u = urlparse(self.path); q = parse_qs(u.query); body = self.rfile.read(int(self.headers.get("Content-Length") or 0)); p = unquote(u.path)
        if p == "/_ctl": S.update(json.loads(body)); return self.out(200, {})
        if p == "/_log": return self.out(200, {"log": S["log"], "docs": S["docs"], "signups": S["signups"]})
        if S["mode"] == "down": return self.out(503, {"error": {"message": "down"}})
        if S["mode"] == "slow": time.sleep(3)
        if p.startswith("/securetoken"):
            t = parse_qs(body.decode()).get("refresh_token", [""])[0]
            if t == S["good"] or t.startswith("new-"): return self.out(200, {"user_id": S["uid"] if t == S["good"] else t[4:], "id_token": "tok", "refresh_token": t, "expires_in": "3600"})
            return self.out(400, {"error": {"code": 400, "message": "INVALID_REFRESH_TOKEN"}})
        if "accounts:signUp" in p: S["signups"] += 1; n = "New%d" % S["signups"]; return self.out(200, {"localId": n, "idToken": "tok", "refreshToken": "new-" + n, "expiresIn": "3600"})
        if self.headers.get("Authorization") != "Bearer tok" or S["mode"] == "denied": return self.out(403, {"error": {"message": "denied"}})
        path = p.split("/documents", 1)[1].strip("/")
        if method == "POST": return self.out(200, [{"readTime": "x"}])
        if method == "PATCH":
            mask = q.get("updateMask.fieldPaths"); S["log"].append({"path": path, "mask": mask})
            if not mask: return self.out(400, {"error": {"message": "a write without a mask would erase the record"}})
            d = S["docs"].setdefault(path, {})
            for k, v in json.loads(body)["fields"].items():
                if k in mask: d[k] = dec(v)
            return self.out(200, {})
        name = "projects/x/databases/(default)/documents/"
        if len(path.split("/")) % 2 == 0:
            return self.out(200, {"name": name + path, "fields": {k: enc(v) for k, v in S["docs"][path].items()}}) if path in S["docs"] else self.out(404, {"error": {"message": "none"}})
        return self.out(200, {"documents": [{"name": name + k, "fields": {a: enc(b) for a, b in v.items()}} for k, v in S["docs"].items() if k.rsplit("/", 1)[0] == path]})

    def do_GET(self): self.handle_any("GET")
    def do_POST(self): self.handle_any("POST")
    def do_PATCH(self): self.handle_any("PATCH")


ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()

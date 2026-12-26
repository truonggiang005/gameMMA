#!/usr/bin/env python3
"""Máy chủ AI GIẢ để test đường HTTP: python3 tests/mock_ai.py [cổng] [file_log]"""
import json, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
LOG = sys.argv[2] if len(sys.argv) > 2 else None

class H(BaseHTTPRequestHandler):
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if LOG:
            with open(LOG, "a") as f:
                f.write(json.dumps({"path": self.path, "key": self.headers.get("x-api-key"), "body": body}, ensure_ascii=False) + "\n")
        if self.path == "/error":
            self.send_response(500); self.end_headers(); return
        if self.path == "/slow":
            time.sleep(4)
        reply = {"reply": "MOCK: thầy nghe rồi.", "suggestions": ["Vâng"], "tactic": "defense", "money": 999999}
        out = json.dumps({"content": [{"type": "text", "text": json.dumps(reply, ensure_ascii=False)}]}).encode()
        try:
            self.send_response(200); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(out))); self.end_headers(); self.wfile.write(out)
        except OSError:
            pass
    def log_message(self, *a):
        pass

ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 8765), H).serve_forever()

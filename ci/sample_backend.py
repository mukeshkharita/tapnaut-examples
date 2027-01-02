"""A tiny backend for the sample apps' tests, and the Sample Calls web app.

    python3 ci/sample_backend.py [port [address]]        # default 18765, on all addresses

API (JSON):
    GET    /message          {"text": ...}: the latest message (the apps' Sync button reads it)
    PUT    /message          {"text": ...}: set it (tests' setup, the web app's Send)
    DELETE /message          clear it
    GET    /flaky/<name>     500 the first two times for each name, then 200: for testing --retries
    GET    /health           {"ok": true}

Web app (a browser phone in tests): GET /web/  Sample Calls web: send a message, call with the
camera, an icon-only bell button, a confirm dialog, and a console line.
"""

import json
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

STATE = {"text": "", "flaky": {}}

WEB = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Sample Calls web</title>
<style>body{font:16px system-ui;margin:24px} button,input{font:inherit;margin:4px 0;padding:8px}
.icon-bell{width:44px;height:44px;border-radius:22px;background:#fc3 url() center}
video{width:320px;height:240px;background:#000;display:block;margin-top:8px}</style></head>
<body>
<h1>Sample Calls web</h1>
<p id="status">Ready</p>
<input id="name" placeholder="Your name">
<input id="message" placeholder="Message">
<button id="send">Send</button>
<p id="latest">No messages</p>
<button id="call">Call Alice</button>
<button class="icon-bell" aria-hidden="true"></button>
<button id="clear">Clear chat</button>
<video id="camera" data-testid="camera" autoplay muted playsinline hidden></video>
<script>
const $ = id => document.getElementById(id);
async function refresh() {
  const m = await (await fetch('/message')).json();
  $('latest').textContent = m.text ? 'Latest: ' + m.text : 'No messages';
}
$('send').onclick = async () => {
  const who = $('name').value || 'Someone';
  await fetch('/message', {method: 'PUT', headers: {'Content-Type': 'application/json'},
                           body: JSON.stringify({text: who + ': ' + $('message').value})});
  $('message').value = '';
  $('status').textContent = 'Sent';
  refresh();
};
$('call').onclick = async () => {
  $('status').textContent = 'Calling Alice';
  const cam = $('camera');
  cam.hidden = false;
  cam.srcObject = await navigator.mediaDevices.getUserMedia({video: true});
  $('status').textContent = 'In call with Alice';
};
document.querySelector('.icon-bell').onclick = () => { $('status').textContent = 'Bell rang'; };
$('clear').onclick = async () => {
  if (confirm('Clear the chat?')) {
    await fetch('/message', {method: 'DELETE'});
    $('status').textContent = 'Chat cleared';
    refresh();
  }
};
setInterval(refresh, 1000);
refresh();
console.log('web app loaded');
</script></body></html>"""


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def _json(self, code, data):
        body = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/message":
            return self._json(200, {"text": STATE["text"]})
        if self.path == "/health":
            return self._json(200, {"ok": True})
        if self.path.startswith("/flaky/"):
            seen = STATE["flaky"].get(self.path, 0)
            STATE["flaky"][self.path] = seen + 1
            return self._json(500 if seen < 2 else 200, {"call": seen + 1})
        if self.path in ("/web", "/web/"):
            body = WEB.encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            return self.wfile.write(body)
        self._json(404, {"error": "not found"})

    def do_PUT(self):
        if self.path != "/message":
            return self._json(404, {"error": "not found"})
        data = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        STATE["text"] = str(data.get("text", ""))[:500]
        self._json(200, {"text": STATE["text"]})

    def do_DELETE(self):
        if self.path != "/message":
            return self._json(404, {"error": "not found"})
        STATE["text"] = ""
        self._json(200, {"text": ""})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 18765
    address = sys.argv[2] if len(sys.argv) > 2 else "0.0.0.0"
    server = ThreadingHTTPServer((address, port), Handler)  # fails loudly if the port is taken
    print(f"Sample backend on port {port}", flush=True)
    server.serve_forever()

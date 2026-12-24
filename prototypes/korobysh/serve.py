"""Local GLB viewer and preview images for the separate Flutter prototype."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from shutil import copyfileobj
from urllib.parse import urlsplit


HERE = Path(__file__).resolve().parent
THREE = HERE.parents[2] / "2a-logistic-site" / "node_modules" / "three"
ORIGIN = "http://127.0.0.1:58247"

ROUTES = {"/": (HERE / "viewer.html", "text/html; charset=utf-8")}
ROUTES["/viewer.html"] = ROUTES["/"]
ROUTES["/stage.html"] = (HERE / "stage.html", "text/html; charset=utf-8")
ROUTES["/motion.js"] = (HERE / "motion.js", "text/javascript; charset=utf-8")
ROUTES["/workshop.mjs"] = (HERE / "workshop.mjs", "text/javascript; charset=utf-8")
ROUTES["/development.mjs"] = (HERE / "development.mjs", "text/javascript; charset=utf-8")
for model in ("warehouse", "dragon", "visit"):
    ROUTES[f"/{model}.glb"] = (HERE / f"{model}.glb", "model/gltf-binary")
    ROUTES[f"/{model}.png"] = (HERE / f"{model}.png", "image/png")

ROUTES["/helped.png"] = (HERE / "helped.png", "image/png")

# Only the two Three.js modules and the complete dependency tree of these
# two addons. No incoming path is ever joined to a directory on disk.
for script in (
    "build/three.module.js",
    "build/three.core.js",
    "examples/jsm/controls/OrbitControls.js",
    "examples/jsm/loaders/GLTFLoader.js",
    "examples/jsm/utils/BufferGeometryUtils.js",
):
    ROUTES[f"/three/{script}"] = (THREE / script, "text/javascript; charset=utf-8")


class ViewerHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        self._serve(send_body=True)

    def do_HEAD(self):
        self._serve(send_body=False)

    def _serve(self, send_body):
        entry = ROUTES.get(urlsplit(self.path).path)
        if not entry or not entry[0].is_file() or entry[0].is_symlink():
            self.send_error(404)
            return
        path, mime = entry
        with path.open("rb") as source:
            self.send_response(200)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(path.stat().st_size))
            self.send_header("Cache-Control", "no-cache")
            self.send_header("X-Content-Type-Options", "nosniff")
            if mime == "image/png":
                self.send_header("Access-Control-Allow-Origin", ORIGIN)
            self.end_headers()
            if send_body:
                copyfileobj(source, self.wfile)


if __name__ == "__main__":
    with ThreadingHTTPServer(("127.0.0.1", 58249), ViewerHandler) as server:
        print("http://127.0.0.1:58249/", flush=True)
        server.serve_forever()

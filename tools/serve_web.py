"""Shows a web export of the game in the browser on this computer: python serve_web.py [FOLDER] [--port 8060] [--no-browser]

A web page can only use threads, which the game needs, if its server sends two extra headers, and it cannot be
opened as a file. So this serves FOLDER (without one: the folder this file is in) with those headers, to this
computer only, and opens the browser. Needs nothing but Python. Ctrl+C or closing the window stops it.
"""

import argparse
import functools
import http.server
import pathlib
import webbrowser


class Handler(http.server.SimpleHTTPRequestHandler):
    # Windows may have another idea of these.
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".js": "text/javascript",
        ".wasm": "application/wasm",
    }

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-cache")  # A newer export shows at once.
        super().end_headers()

    def log_message(self, *args):
        pass


def main():
    parser = argparse.ArgumentParser(description="Shows a web export of the game in the browser.")
    parser.add_argument("folder", nargs="?", default=pathlib.Path(__file__).resolve().parent)
    parser.add_argument("--port", type=int, default=8060)
    parser.add_argument("--no-browser", action="store_true")
    args = parser.parse_args()
    if not (pathlib.Path(args.folder) / "index.html").is_file():
        parser.error(f"there is no index.html in {args.folder}")
    server = http.server.ThreadingHTTPServer(
        ("127.0.0.1", args.port), functools.partial(Handler, directory=str(args.folder)))
    address = f"http://localhost:{args.port}/"
    print(f"The game is at {address}\nKeep this window open while you play. Ctrl+C stops it.", flush=True)
    if not args.no_browser:
        webbrowser.open(address)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Serves the download site: tools/serve_site.py FOLDER PORT

Only files that are there, only for reading, no folder listings. Made to sit behind a
tunnel or proxy that does the HTTPS, so it listens on this computer only.
"""
import sys
from functools import partial
from http import HTTPStatus
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer


class Files(SimpleHTTPRequestHandler):
    server_version = "files"
    sys_version = ""
    protocol_version = "HTTP/1.1"
    timeout = 60
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map,
                      ".pck": "application/octet-stream", ".sig": "application/octet-stream"}

    def list_directory(self, path):
        self.send_error(HTTPStatus.NOT_FOUND)

    def send_head(self):
        if "/." in self.path:
            self.send_error(HTTPStatus.NOT_FOUND)
            return None
        return super().send_head()

    def end_headers(self):
        # A version's files never change. What's newest does.
        fixed = self.path.startswith("/download/")
        self.send_header("Cache-Control", "public, max-age=31536000, immutable" if fixed else "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()


if __name__ == "__main__":
    folder, port = sys.argv[1], int(sys.argv[2])
    ThreadingHTTPServer(("127.0.0.1", port), partial(Files, directory=folder)).serve_forever()

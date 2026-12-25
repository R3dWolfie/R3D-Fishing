#!/usr/bin/env python3
"""Serves the download site: tools/serve_site.py FOLDER PORT

Only files that are there, only for reading, no folder listings. Made to sit behind a
tunnel or proxy that does the HTTPS, so it listens on this computer only.

A browser may ask for a piece of a file ("Range: bytes=0-1"). iPhones play no film without it.
"""
import os
import re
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
        self.left = None
        if "/." in self.path:
            self.send_error(HTTPStatus.NOT_FOUND)
            return None
        asked = re.fullmatch(r"bytes=(\d*)-(\d*)", self.headers.get("Range", "").strip())
        path = self.translate_path(self.path)
        if asked is None or asked.groups() == ("", "") or not os.path.isfile(path):
            return super().send_head()
        size = os.path.getsize(path)
        first, last = asked.groups()
        begin = int(first) if first else max(0, size - int(last))
        end = min(int(last), size - 1) if first and last else size - 1
        if begin > end or begin >= size:
            self.send_response(HTTPStatus.REQUESTED_RANGE_NOT_SATISFIABLE)
            self.send_header("Content-Range", f"bytes */{size}")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return None
        f = open(path, "rb")
        f.seek(begin)
        self.left = end - begin + 1
        self.send_response(HTTPStatus.PARTIAL_CONTENT)
        self.send_header("Content-Type", self.guess_type(path))
        self.send_header("Content-Range", f"bytes {begin}-{end}/{size}")
        self.send_header("Content-Length", str(self.left))
        self.end_headers()
        return f

    def copyfile(self, source, outputfile):
        if self.left is None:
            return super().copyfile(source, outputfile)
        while self.left > 0:
            part = source.read(min(self.left, 1 << 16))
            if not part:
                break
            outputfile.write(part)
            self.left -= len(part)

    def end_headers(self):
        # A version's files never change. What's newest does.
        fixed = self.path.startswith("/download/")
        self.send_header("Cache-Control", "public, max-age=31536000, immutable" if fixed else "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Accept-Ranges", "bytes")
        super().end_headers()


if __name__ == "__main__":
    folder, port = sys.argv[1], int(sys.argv[2])
    ThreadingHTTPServer(("127.0.0.1", port), partial(Files, directory=folder)).serve_forever()

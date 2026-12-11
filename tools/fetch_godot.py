#!/usr/bin/env python3
"""Baixa o Godot (Linux, sem editor gráfico necessário) e só os export templates que o jogo usa.

Uso: python3 tools/fetch_godot.py [pasta]      (padrão: ~/.cache/remorse-godot)

- O executável fica em <pasta>/godot.
- Os templates vão para ~/.local/share/godot/export_templates/<versão>/, onde o Godot procura.
- O pacote oficial de templates tem 1,35 GB; aqui só os 4 arquivos necessários (web sem threads,
  Windows e Linux) são lidos de dentro do .tpz com pedidos HTTP por faixa (Range), ~170 MB.
- O que já existe não é baixado de novo (o GitHub Actions guarda as duas pastas em cache).
Só usa a biblioteca padrão do Python.
"""
import os
import shutil
import stat
import sys
import time
import urllib.request
import zipfile

VERSION = "4.8-stable"
BASE = f"https://github.com/godotengine/godot/releases/download/{VERSION}/"
EDITOR_ZIP = f"Godot_v{VERSION}_linux.x86_64.zip"
EDITOR_BIN = f"Godot_v{VERSION}_linux.x86_64"
TEMPLATES_TPZ = f"Godot_v{VERSION}_export_templates.tpz"
TEMPLATES = ["version.txt", "web_nothreads_release.zip", "windows_release_x86_64.exe", "linux_release.x86_64"]


class RangeFile:
    """Arquivo remoto que o zipfile consegue ler aos pedaços (HTTP Range)."""

    def __init__(self, url):
        self.origin = url
        self.pos = 0
        self._resolve()

    def _resolve(self):
        # o GitHub redireciona para um link assinado que expira; guarda o destino final
        req = urllib.request.Request(self.origin, method="HEAD")
        with urllib.request.urlopen(req, timeout=60) as r:
            self.size = int(r.headers["Content-Length"])
            self.url = r.url

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, off, whence=0):
        self.pos = off if whence == 0 else (self.pos + off if whence == 1 else self.size + off)
        return self.pos

    def read(self, n=-1):
        if n < 0:
            n = self.size - self.pos
        if n == 0 or self.pos >= self.size:
            return b""
        end = min(self.size, self.pos + n) - 1
        for attempt in range(4):
            try:
                req = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})
                with urllib.request.urlopen(req, timeout=120) as r:
                    data = r.read()
                break
            except OSError:
                if attempt == 3:
                    raise
                time.sleep(2 * (attempt + 1))
                self._resolve()   # link expirado ou rede instável: pede um novo
        self.pos += len(data)
        return data


def download(url, out):
    tmp = out + ".part"
    with urllib.request.urlopen(url, timeout=120) as r, open(tmp, "wb") as f:
        shutil.copyfileobj(r, f, 8 << 20)
    os.replace(tmp, out)


def main():
    dest = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/.cache/remorse-godot")
    os.makedirs(dest, exist_ok=True)
    godot = os.path.join(dest, "godot")
    if not os.path.exists(godot):
        print("baixando", EDITOR_ZIP)
        zpath = os.path.join(dest, EDITOR_ZIP)
        download(BASE + EDITOR_ZIP, zpath)
        with zipfile.ZipFile(zpath) as z, z.open(EDITOR_BIN) as src, open(godot, "wb") as o:
            shutil.copyfileobj(src, o, 8 << 20)
        os.remove(zpath)
        os.chmod(godot, os.stat(godot).st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    print("godot:", godot)

    data_home = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    tdir = os.path.join(data_home, "godot", "export_templates", VERSION.replace("-", "."))
    os.makedirs(tdir, exist_ok=True)
    missing = [t for t in TEMPLATES if not os.path.exists(os.path.join(tdir, t))]
    if missing:
        z = zipfile.ZipFile(RangeFile(BASE + TEMPLATES_TPZ))
        for name in missing:
            out = os.path.join(tdir, name)
            print("extraindo", name)
            with z.open("templates/" + name) as src, open(out + ".part", "wb") as o:
                shutil.copyfileobj(src, o, 8 << 20)
            os.replace(out + ".part", out)
    print("templates:", tdir, sorted(os.listdir(tdir)))


if __name__ == "__main__":
    main()

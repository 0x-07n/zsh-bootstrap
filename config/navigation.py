"""Path candidates, guarded previews and ripgrep results for Zsh."""
import argparse
import base64
import functools
from fnmatch import fnmatchcase
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys

EXCLUDED = (".git", "node_modules", ".venv", ".cache", "__pycache__", ".pytest_cache")
SECRET_NAMES = (
    ".ssh", ".gnupg", ".aws", ".kube", ".env", ".env.*", ".envrc", ".netrc",
    ".npmrc", ".pypirc", "credentials", "credentials.*", "secret", "secrets",
    "secret.*", "secrets.*", "*.secret", "*.secrets", "*-secret.*", "*-secrets.*",
    "*.tfstate*", "*.key", "*.pem",
    "*.p12", "*.pfx", "*.kdbx", "id_rsa*", "id_ed25519*", "id_ecdsa*", "id_dsa*",
)
PRIVATE_KEY = re.compile(rb"-----BEGIN [^\r\n]*PRIVATE KEY(?: BLOCK)?-----|PuTTY-User-Key-File-")
CONTROL = re.compile(r"[\x00-\x1f\x7f-\x9f]")
MAX_BYTES = 1024 * 1024
PREVIEW_WINDOW = "--preview-window=right,55%,border-left,<40(down,50%,border-top)"


def paths(args):
    fd = shutil.which("fd") or shutil.which("fdfind")
    if fd:
        command = [fd, "--hidden", "--color=never"]
        for file_type in {"file": "fl", "path": "fdl", "dir": "d"}[args.kind]:
            command += ["--type", file_type]
        if args.all:
            command += ["--no-ignore"]
        else:
            for name in EXCLUDED:
                command += ["--exclude", name]
        command += ["--print0", "--", "", args.root]
    elif args.kind == "file" and shutil.which("rg"):
        command = ["rg", "--no-config", "--files", "--hidden", "--null"]
        if args.all:
            command += ["--no-ignore"]
        else:
            command += [arg for name in EXCLUDED for arg in ("--glob", f"!{name}")]
        command += ["--", args.root]
    else:
        root = os.path.abspath(args.root) if args.root.startswith("-") else args.root
        command = ["find", root, "-mindepth", "1"]
        if not args.all:
            command += ["(", "-name", EXCLUDED[0]]
            for name in EXCLUDED[1:]:
                command += ["-o", "-name", name]
            command += [")", "-prune", "-o"]
        if args.kind == "dir":
            command += ["-type", "d"]
        else:
            command += ["(", "-type", "f", "-o", "-type", "l"]
            if args.kind == "path":
                command += ["-o", "-type", "d"]
            command += [")"]
        command += ["-print0"]
    if args.null:
        return subprocess.call(command)

    # The upstream Zsh widgets and completion accept newline-delimited paths.
    # Skip newline-containing names so they cannot become partial paths.
    with subprocess.Popen(command, stdout=subprocess.PIPE) as process:
        pending = b""
        while chunk := process.stdout.read1(65536):
            records = (pending + chunk).split(b"\0")
            pending = records.pop()
            for record in records:
                if b"\n" not in record and b"\r" not in record:
                    sys.stdout.buffer.write(record + b"\n")
        return process.wait()


def sensitive(path):
    return any(fnmatchcase(part.lower(), pattern)
               for part in path.parts for pattern in SECRET_NAMES)


def inspect(path):
    """Return a resolved path and bounded text, or a message for the preview."""
    try:
        if sensitive(path):
            return path, None, "Aperçu masqué (fichier potentiellement sensible)."
        target = path.resolve(strict=True)
        if sensitive(target):
            return target, None, "Aperçu masqué (cible potentiellement sensible)."
        mode = target.stat().st_mode
        if stat.S_ISDIR(mode):
            return target, None, ""
        if not stat.S_ISREG(mode):
            return target, None, "Type de fichier sans aperçu."
        # Non-blocking open and fstat prevent a FIFO replacement from hanging.
        fd = os.open(target, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
        with os.fdopen(fd, "rb") as stream:
            info = os.fstat(stream.fileno())
            if not stat.S_ISREG(info.st_mode):
                return target, None, "Type de fichier sans aperçu."
            if info.st_size > MAX_BYTES:
                return target, None, f"Fichier volumineux ({info.st_size} octets)."
            data = stream.read(MAX_BYTES + 1)
        if len(data) > MAX_BYTES:
            return target, None, "Fichier volumineux."
        if PRIVATE_KEY.search(data):
            return target, None, "Aperçu masqué (clé privée)."
        if b"\0" in data:
            return target, None, "Fichier binaire."
        try:
            data.decode("utf-8")
        except UnicodeDecodeError:
            return target, None, "Fichier binaire ou encodage non UTF-8."
        return target, data, ""
    except (OSError, RuntimeError):
        return path, None, "Fichier illisible, absent ou lien symbolique invalide."


def preview(path, line=None):
    target, data, message = inspect(path)
    if message:
        print(message)
        return
    if path.is_symlink():
        print(f"Lien → {str(target)!r}", flush=True)
    if data is None:
        eza = shutil.which("eza")
        command = ([eza, "--tree", "--level=2", "--all", "--icons=always",
                    "--color=always", "--group-directories-first", "--", str(target)]
                   if eza else ["ls", "-A", "--color=always", "--", str(target)])
        with subprocess.Popen(command, stdout=subprocess.PIPE) as process:
            for _, row in zip(range(200), process.stdout):
                sys.stdout.buffer.write(row)
            process.stdout.close()
        return
    start, end = (max(1, line - 8), line + 150) if line else (1, 200)
    bat = shutil.which("bat") or shutil.which("batcat")
    if bat:
        command = [bat, "--no-config", "--color=always", "--paging=never", "--style=numbers",
                   "--file-name", str(target), "--line-range", f"{start}:{end}"]
        if line:
            command += ["--highlight-line", str(line)]
        subprocess.run(command, input=data, check=False)
    else:
        for index, row in enumerate(data.decode().splitlines()[start - 1:end], start):
            print(f"{index:6}  {CONTROL.sub(' ', row)}")


def rg_value(value):
    return value["text"] if "text" in value else os.fsdecode(base64.b64decode(value["bytes"]))


def matches(query, exhaustive):
    if not query:
        return 0
    command = ["rg", "--no-config", "--json", "--hidden", "--smart-case"]
    if exhaustive:
        command += ["--no-ignore"]
    for pattern in SECRET_NAMES if exhaustive else (*EXCLUDED, *SECRET_NAMES):
        command += ["--iglob", f"!{pattern}"]
    command += ["--", query, "."]
    safe = functools.lru_cache(maxsize=2048)(lambda path: inspect(Path(path))[1] is not None)
    with subprocess.Popen(command, stdout=subprocess.PIPE) as process:
        for record in process.stdout:
            event = json.loads(record)
            if event["type"] != "match":
                continue
            match = event["data"]
            path = rg_value(match["path"])
            if not safe(path):
                continue
            line = match["line_number"]
            snippet = CONTROL.sub(" ", rg_value(match["lines"]).rstrip("\r\n"))[:400]
            display = CONTROL.sub(" ", path)
            # Field one is ASCII JSON, so tabs, colons, and newlines in paths
            # never change how the selection is decoded.
            print(f"{json.dumps([path, line])}\t{display}:{line}: {snippet}", flush=True)
        status = process.wait()
        return 0 if status == 1 else status


def search(query, exhaustive):
    if not shutil.which("rg"):
        print("ripgrep est requis pour fr.", file=sys.stderr)
        return 127
    helper = 'python3 "$_ZSH_BOOTSTRAP_NAV_HELPER"'
    environment = dict(os.environ, _ZSH_BOOTSTRAP_NAV_HELPER=os.path.abspath(__file__))
    mode = " --all" if exhaustive else ""
    reload = f"{helper} matches{mode} -- {{q}}"
    preview_command = f"{helper} preview-result {{1}}"
    result = subprocess.run(
        ["fzf", "--disabled", "--no-multi", "--delimiter=\t", "--with-nth=2..",
         "--query", query, "--prompt", "rg> ", PREVIEW_WINDOW, "--preview", preview_command,
         "--bind", f"start:reload:{reload}", "--bind", f"change:reload:{reload}"],
        input=b"", stdout=subprocess.PIPE, env=environment,
    )
    if result.returncode or not result.stdout:
        return result.returncode or 1
    path, line = json.loads(result.stdout.split(b"\t", 1)[0])
    os.execvp("nvim", ["nvim", f"+{line}", "--", path])


def main():
    parser = argparse.ArgumentParser()
    actions = parser.add_subparsers(dest="action", required=True)
    path_parser = actions.add_parser("paths")
    path_parser.add_argument("kind", choices=("file", "dir", "path"))
    path_parser.add_argument("--root", default=".")
    path_parser.add_argument("--all", action="store_true")
    path_parser.add_argument("--null", action="store_true")
    for action in ("preview", "preview-result", "matches", "search"):
        action_parser = actions.add_parser(action)
        action_parser.add_argument("value", nargs="?", default="")
        if action in ("matches", "search"):
            action_parser.add_argument("--all", action="store_true")
    args = parser.parse_args()
    if args.action == "paths":
        return paths(args)
    if args.action == "preview":
        return preview(Path(args.value))
    if args.action == "preview-result":
        path, line = json.loads(args.value)
        return preview(Path(path), line)
    if args.action == "matches":
        return matches(args.value, args.all)
    return search(args.value, args.all)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except BrokenPipeError:
        # FZF can stop reading as soon as the user selects an entry.
        os._exit(0)
    except OSError as error:
        print(error, file=sys.stderr)
        sys.exit(1)

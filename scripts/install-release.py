"""Install an upstream binary release after checking its GitHub asset digest."""
import hashlib
import hmac
import json
import os
from pathlib import Path
import platform
import shutil
import sys
import tarfile
import tempfile
import urllib.request

REPOSITORIES = {
    "starship": "starship/starship",
    "eza": "eza-community/eza",
    "zoxide": "ajeetdsouza/zoxide",
}


def archive_name(tool, tag):
    arch = platform.machine()
    arch = {"armv7l": "armv7", "i386": "i686", "i586": "i686"}.get(arch, arch)
    if tool == "eza":
        targets = {
            "x86_64": "x86_64-unknown-linux-musl",
            "aarch64": "aarch64-unknown-linux-gnu_no_libgit",
            "armv7": "arm-unknown-linux-gnueabihf_no_libgit",
        }
        if arch in targets:
            return f"eza_{targets[arch]}.tar.gz"
    elif arch in {"x86_64", "aarch64", "i686", "armv7"}:
        suffix = "musleabihf" if arch == "armv7" else "musl"
        if tool == "starship":
            return f"starship-{arch}-unknown-linux-{suffix}.tar.gz"
        return f"zoxide-{tag.lstrip('v')}-{arch}-unknown-linux-{suffix}.tar.gz"
    raise ValueError(f"Architecture non prise en charge : {arch}.")


def install(tool, destination):
    repository = REPOSITORIES[tool]
    release_url = f"https://api.github.com/repos/{repository}/releases/latest"
    with urllib.request.urlopen(release_url, timeout=30) as response:
        release = json.load(response)
    name = archive_name(tool, release["tag_name"])
    asset = next((item for item in release["assets"] if item["name"] == name), {})
    digest = asset.get("digest") or ""
    if not digest.startswith("sha256:"):
        raise ValueError(f"Empreinte SHA-256 indisponible pour {name}.")
    url = asset["browser_download_url"]
    if not url.startswith(f"https://github.com/{repository}/releases/download/"):
        raise ValueError("URL de téléchargement inattendue.")
    with tempfile.TemporaryDirectory(dir=destination.parent) as directory:
        archive = Path(directory) / name
        with urllib.request.urlopen(url, timeout=60) as response, archive.open("wb") as stream:
            shutil.copyfileobj(response, stream)
        actual = hashlib.sha256(archive.read_bytes()).hexdigest()
        if not hmac.compare_digest(actual, digest[len("sha256:"):]):
            raise ValueError("Empreinte SHA-256 incorrecte.")
        binary = Path(directory) / tool
        with tarfile.open(archive, "r:gz") as bundle, binary.open("wb") as stream:
            member = next((item for item in bundle
                           if item.name in (tool, f"./{tool}") and item.isfile()), None)
            if member is None:
                raise ValueError(f"Binaire {tool} absent de l’archive.")
            with bundle.extractfile(member) as source:
                shutil.copyfileobj(source, stream)
        binary.chmod(0o755)
        os.replace(binary, destination)


if __name__ == "__main__":
    tool, destination = sys.argv[1:]
    try:
        install(tool, Path(destination))
    except (OSError, ValueError, KeyError, tarfile.TarError) as error:
        sys.exit(f"[ERROR] {tool} : {error}")

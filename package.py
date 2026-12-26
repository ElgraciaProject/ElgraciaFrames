"""Build the installable ZIP from the 3.3.5a manifest and test the extracted addon."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parent


def package(tag=None):
    toc, = ROOT.glob("*.toc")
    name = toc.stem
    text = toc.read_text(encoding="utf-8-sig")
    component = r"(?:0|[1-9][0-9]{0,3})"
    version = re.search(rf"^## Version: ({component}\.{component}\.{component})$", text, re.M)
    if not version or "## Interface: 30300" not in text.splitlines():
        raise ValueError(f"Проверьте версию и Interface в {toc.name}")
    expected = "v" + version[1]
    if tag is not None and tag != expected:
        raise ValueError(f"Тег {tag} расходится с версией {expected} из {toc.name}")

    files = [line.strip() for line in text.splitlines() if line.strip() and not line.startswith("#")]
    if not files or len(files) != len(set(files)) or not all(re.fullmatch(r"\w+\.lua", f) for f in files):
        raise ValueError(f"Проверьте список файлов в {toc.name}")
    output = ROOT / "dist"
    output.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as temp:
        archive = Path(temp) / (name + ".zip")
        with zipfile.ZipFile(archive, "w") as z:
            for filename in [toc.name, *files]:
                source = (ROOT / filename).read_text(encoding="utf-8")
                info = zipfile.ZipInfo(f"{name}/{filename}")
                info.external_attr = 0o100644 << 16
                z.writestr(info, source.replace("\n", "\r\n").encode("utf-8"), zipfile.ZIP_DEFLATED)
        with zipfile.ZipFile(archive) as z:
            z.extractall(temp)
        subprocess.run(["lua5.1", "tests/run.lua", str(Path(temp) / name)], cwd=ROOT, check=True)
        record = {"name": name, "version": expected, "filename": archive.name, "nolib": False,
                  "metadata": [{"flavor": "wrath", "interface": 30300}]}
        (output / "release.json").write_text(json.dumps({"releases": [record]}, indent=2) + "\n", encoding="utf-8")
        archive.replace(output / archive.name)
    print(f"{name} {expected} — dist/{name}.zip")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag", help="Тег выпуска, например v1.1.0")
    package(parser.parse_args().tag)

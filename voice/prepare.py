"""Developer build. No installation, no Python required on the player's PC."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
from urllib.request import urlopen
from zipfile import ZipFile

BASE = Path(__file__).resolve().parent
WHEEL = ("https://files.pythonhosted.org/packages/c0/4c/deb0861f7da9696f8a255f1731bb73e9412cca29c4b3888a3fcb2a930a59/vosk-0.3.45-py3-none-win_amd64.whl",
         "6994ddc68556c7e5730c3b6f6bad13320e3519b13ce3ed2aa25a86724e7c10ac")
MODEL = ("https://alphacephei.com/vosk/models/vosk-model-small-ru-0.22.zip",
         "961d5ff98a17f4aa6de69864d0aa71fa5bac682301d2b5d17a3f24c5c99a46d4")
DLLS = ["libvosk.dll","libwinpthread-1.dll","libstdc++-6.dll","libgcc_s_seh-1.dll"]

def verified(spec, cache):
    url, expected = spec
    file = cache / url.rsplit("/",1)[1]
    if not file.exists():
        with urlopen(url, timeout=120) as src, file.open("xb") as dst:
            shutil.copyfileobj(src, dst)
    if hashlib.sha256(file.read_bytes()).hexdigest()!=expected:
        raise ValueError(f"Wrong SHA-256 for {file}")
    return file

def build():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cc", default="x86_64-w64-mingw32-gcc")
    parser.add_argument("--cache", type=Path)
    parser.add_argument("--output", type=Path, default=BASE/"runtime")
    args = parser.parse_args()
    out = args.output.resolve()
    if out.exists():
        parser.error("Destination exists. Choose an empty location with --output.")
    out.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as temp:
        cache = args.cache or Path(temp)
        cache.mkdir(parents=True,exist_ok=True)
        dest = Path(temp)/"runtime"
        dest.mkdir()
        with ZipFile(verified(WHEEL,cache)) as z:
            for name in DLLS:
                (dest/name).write_bytes(z.read("vosk/"+name))
        with ZipFile(verified(MODEL,cache)) as z:
            z.extractall(temp)
        (Path(temp)/"vosk-model-small-ru-0.22").rename(dest/"ru")
        shutil.copytree(BASE/"licenses",dest/"licenses")
        subprocess.run([args.cc,"-std=c11","-Wall","-Wextra","-Werror","-O2","-s","-mwindows",
                        "-finput-charset=UTF-8","-fexec-charset=UTF-8",str(BASE/"listener.c"),
                        str(dest/"libvosk.dll"),"-lwinmm","-o",str(dest/"LostVoice.exe")],check=True)
        dest.rename(out)
    print(out)

if __name__=="__main__":
    build()

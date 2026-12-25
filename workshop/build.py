"""Builds the workshop as a program for Windows that needs nothing installed: Modular-Creatures-Workshop.zip.

    python workshop/build.py [--out dist] [--love love-11.5-win64.zip]

It joins this folder with LOVE's own files, as LOVE's wiki describes it for finished games, and puts the plans and the
example creatures beside it. LOVE is downloaded once from its releases and has to be the very file named here.
"""
import argparse, hashlib, io, json, os, sys, tempfile, urllib.request, zipfile

LOVE = "https://github.com/love2d/love/releases/download/11.5/love-11.5-win64.zip"
SHA256 = "ba6e56be2685e53c817749c4a5007f51137136fe5a3ab64920508babc2e74369"
NAME = "Modular-Creatures-Workshop"
HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
README = """Modular Creatures Workshop {version}

The editor for bodies and poses of Modular Creatures, a mod for Mud and Blood. Unpack the whole folder and start
Workshop.exe. Nothing has to be installed. Windows may ask before the first start, because the program isn't signed:
click "More info", then "Run anyway".

Workshop.exe          the window
workshop-cmd.exe      the same program for a command line: workshop-cmd --help
Modular-Creatures     the plans it works with. Leave this folder where it is
Example-Creatures     twelve creatures to look at. Drop the folder on the window to open it

This is a program, not a mod, so don't drop it on the QuarterMaster launcher. Keep your own creatures in a folder
outside this one, and you can replace it with a newer version at any time.

The guides: https://github.com/Gamiseus/Modular-Creatures#if-you-want-to-make-a-creature

The program runs on LOVE 11.5 (https://love2d.org). Its licence is in LOVE-license.txt.
"""


def official(path):
    """LOVE's zip, checked."""
    kept = path or os.path.join(tempfile.gettempdir(), os.path.basename(LOVE))
    if not os.path.isfile(kept):
        with urllib.request.urlopen(LOVE, timeout=120) as r:
            data = r.read()
    else:
        with open(kept, "rb") as f:
            data = f.read()
    if hashlib.sha256(data).hexdigest() != SHA256:
        sys.exit(f"{kept if os.path.isfile(kept) else LOVE} isn't the LOVE 11.5 this was made for")
    if not os.path.isfile(kept):
        with open(kept, "wb") as f:
            f.write(data)
    return zipfile.ZipFile(io.BytesIO(data))


def files_in(folder):
    for at, folders, names in os.walk(folder):
        folders.sort()
        for name in sorted(names):
            if not name.endswith((".bak", ".pyc")):
                path = os.path.join(at, name)
                yield os.path.relpath(path, folder).replace(os.sep, "/"), path


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", default="dist", help="folder for the zip (default: dist)")
    ap.add_argument("--love", help="LOVE's own zip, when it is here already")
    args = ap.parse_args()

    love = official(args.love)
    own = {n.rsplit("/", 1)[1]: love.read(n) for n in love.namelist() if n.endswith((".exe", ".dll", "license.txt"))}
    program = io.BytesIO()
    with zipfile.ZipFile(program, "w", zipfile.ZIP_DEFLATED) as z:
        for name, path in files_in(HERE):
            if name.endswith(".lua"):
                z.write(path, name)
    with open(os.path.join(MOD, "mod.json"), encoding="utf-8") as f:
        version = json.load(f)["version"]

    os.makedirs(args.out, exist_ok=True)
    out = os.path.join(args.out, NAME + ".zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(f"{NAME}/Workshop.exe", own["love.exe"] + program.getvalue())
        z.writestr(f"{NAME}/workshop-cmd.exe", own["lovec.exe"] + program.getvalue())
        for name, data in own.items():
            if name.endswith(".dll"):
                z.writestr(f"{NAME}/{name}", data)
        z.writestr(f"{NAME}/LOVE-license.txt", own["license.txt"])
        z.writestr(f"{NAME}/README.txt", README.format(version=version).replace("\n", "\r\n"))
        for name in ("mod.json", "LICENSE"):
            z.write(os.path.join(MOD, name), f"{NAME}/Modular-Creatures/{name}")
        for folder in ("rig", "lua", "plans"):
            for name, path in files_in(os.path.join(MOD, folder)):
                z.write(path, f"{NAME}/Modular-Creatures/{folder}/{name}")
        for name, path in files_in(os.path.join(MOD, "examples", "example-creatures")):
            z.write(path, f"{NAME}/Example-Creatures/{name}")
    print(f"{out}: {NAME}/ {version}, {os.path.getsize(out) / 1048576:.1f} MB")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Makes a macOS app bundle self-contained (Phase 9).

Copies every non-system dylib that the given binaries need (recursively) into
App.app/Contents/Frameworks, rewrites all references to @rpath/<name>, gives
each executable an rpath to ../Frameworks and drops rpaths that point outside
the bundle. Everything touched is re-signed ad hoc so it keeps running on
Apple Silicon; sign_and_notarize.sh signs it for real afterwards.

    relocate_dylibs.py App.app Contents/MacOS/hs-agent Contents/MacOS/freshclam \\
        Contents/Frameworks/hs_core_ffi.framework/Versions/A/hs_core_ffi

Exits non-zero if a dependency outside /usr/lib and /System remains.
"""
import os
import re
import shutil
import subprocess
import sys

SYSTEM = ("/usr/lib/", "/System/")


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def deps(path):
    """Install names this Mach-O file links (without its own id)."""
    out = run("otool", "-L", path).splitlines()[1:]
    names = [line.strip().split(" (")[0] for line in out if line.strip()]
    own = install_id(path)
    return [n for n in names if n != own]


def install_id(path):
    out = run("otool", "-D", path).splitlines()
    return out[1].strip() if len(out) > 1 else None


def rpaths(path):
    out = run("otool", "-l", path)
    return re.findall(r"cmd LC_RPATH\n\s+cmdsize \d+\n\s+path (.+?) \(offset", out)


def resolve(name, binary, exe_dir):
    """Finds the file behind an install name, as dyld would for this binary."""
    loader = os.path.dirname(binary)
    cands = []
    if name.startswith("@rpath/"):
        rest = name[len("@rpath/"):]
        for rp in rpaths(binary):
            rp = rp.replace("@loader_path", loader).replace("@executable_path", exe_dir)
            cands.append(os.path.join(rp, rest))
        cands += [os.path.join(d, rest) for d in ("/opt/homebrew/lib", "/usr/local/lib")]
    elif name.startswith("@loader_path/"):
        cands.append(os.path.join(loader, name[len("@loader_path/"):]))
    elif name.startswith("@executable_path/"):
        cands.append(os.path.join(exe_dir, name[len("@executable_path/"):]))
    else:
        cands.append(name)
    for c in cands:
        if os.path.exists(c):
            return os.path.realpath(c)
    return None


def is_system(name):
    return name.startswith(SYSTEM)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    app = os.path.abspath(sys.argv[1])
    frameworks = os.path.join(app, "Contents", "Frameworks")
    exe_dir = os.path.join(app, "Contents", "MacOS")
    os.makedirs(frameworks, exist_ok=True)
    roots = [os.path.join(app, b) for b in sys.argv[2:]]
    for r in roots:
        if not os.path.exists(r):
            print(f"missing: {r}", file=sys.stderr)
            return 1

    # Resolve against the original locations first: copied files lose their
    # Homebrew rpaths.
    origin = {}  # bundled path -> original path (for resolving its deps)
    queue = list(roots)
    seen = set()
    touched = set()
    while queue:
        binary = queue.pop()
        if binary in seen:
            continue
        seen.add(binary)
        lookup = origin.get(binary, binary)
        for name in deps(binary):
            if is_system(name):
                continue
            base = os.path.basename(name)
            target = os.path.join(frameworks, base)
            in_bundle = name.startswith("@rpath/") and os.path.exists(target)
            if not in_bundle:
                src = resolve(name, lookup, exe_dir)
                if src is None:
                    print(f"cannot resolve {name} (needed by {binary})", file=sys.stderr)
                    return 1
                if src.startswith(app + "/"):
                    target = src
                elif not os.path.exists(target):
                    shutil.copy2(src, target)
                    os.chmod(target, 0o755)
                    origin[target] = src
                    run("install_name_tool", "-id", f"@rpath/{base}", target)
                    touched.add(target)
            if name != f"@rpath/{base}":
                run("install_name_tool", "-change", name, f"@rpath/{base}", binary)
                touched.add(binary)
            queue.append(target)

    # rpaths: executables look in ../Frameworks, bundled dylibs next to themselves.
    for binary in seen:
        if binary.startswith(exe_dir + "/"):
            want = "@executable_path/../Frameworks"
        elif os.path.dirname(binary) == frameworks:
            want = "@loader_path"
        else:  # inside a framework: Contents/Frameworks/X.framework/Versions/A/X
            want = "@loader_path/" + os.path.relpath(frameworks, os.path.dirname(binary))
        have = rpaths(binary)
        for rp in have:
            if not rp.startswith("@"):
                run("install_name_tool", "-delete_rpath", rp, binary)
                touched.add(binary)
        if want not in have:
            run("install_name_tool", "-add_rpath", want, binary)
            touched.add(binary)

    for t in sorted(touched):
        run("codesign", "--force", "--sign", "-", t)

    bad = []
    for binary in sorted(seen):
        for name in deps(binary):
            if not is_system(name) and not name.startswith("@rpath/"):
                bad.append(f"{binary}: {name}")
        for rp in rpaths(binary):
            if not rp.startswith("@"):
                bad.append(f"{binary}: rpath {rp}")
    if bad:
        print("still pointing outside the bundle:\n  " + "\n  ".join(bad), file=sys.stderr)
        return 1
    print(f"relocated {len(seen) - len(roots)} libraries into {os.path.relpath(frameworks, app)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

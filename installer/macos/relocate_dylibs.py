#!/usr/bin/env python3
"""Makes a macOS app bundle self-contained (Phase 9).

Copies every non-system dylib that the given binaries need (recursively) into
App.app/Contents/Frameworks, rewrites all references to @rpath/<name>, gives
each executable an rpath to ../Frameworks and drops rpaths that point outside
the bundle. Everything touched is re-signed ad hoc so it keeps running on
Apple Silicon; sign_and_notarize.sh signs it for real afterwards.

    relocate_dylibs.py App.app Contents/MacOS/hs-agent Contents/MacOS/freshclam \\
        Contents/Frameworks/hs_core_ffi.framework/Versions/A/hs_core_ffi

Universal binaries are handled slice by slice: each architecture can link
different paths (a per-arch build prefix), and `otool -L` alone only shows the
host's slice. Libraries are taken from the universal dependency prefixes in
$CLAMAV_ROOT, $OPENSSL_ROOT and $YARA_ROOT (their lib/ folders) before
anything else, so an Intel-only Homebrew copy never ends up in the bundle.

Exits non-zero if any slice still depends on something outside /usr/lib and
/System, or if a bundled library lacks an architecture the first binary has.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

SYSTEM = ("/usr/lib/", "/System/")


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def archs(path):
    return run("lipo", "-archs", path).split()


def otool(flag, path, arch):
    return run("otool", "-arch", arch, flag, path)


def install_id(path, arch):
    out = otool("-D", path, arch).splitlines()
    return out[1].strip() if len(out) > 1 else None


def deps_of(path, arch):
    """Install names one slice links (without its own id)."""
    out = otool("-L", path, arch).splitlines()[1:]
    names = [line.strip().split(" (")[0] for line in out if line.strip()]
    own = install_id(path, arch)
    return [n for n in names if n != own]


def deps(path):
    """Install names any slice links, in a stable order."""
    seen = []
    for a in archs(path):
        for n in deps_of(path, a):
            if n not in seen:
                seen.append(n)
    return seen


def rpaths_of(path, arch):
    out = otool("-l", path, arch)
    return re.findall(r"cmd LC_RPATH\n\s+cmdsize \d+\n\s+path (.+?) \(offset", out)


def rpaths(path):
    seen = []
    for a in archs(path):
        for rp in rpaths_of(path, a):
            if rp not in seen:
                seen.append(rp)
    return seen


def fix_rpaths(path, want):
    """Drops absolute rpaths and adds `want`, per slice (slices can differ,
    and install_name_tool refuses an rpath edit that one slice can't take).
    Returns whether anything changed."""
    plan = {}
    for a in archs(path):
        have = rpaths_of(path, a)
        args = []
        for rp in have:
            if not rp.startswith("@"):
                args += ["-delete_rpath", rp]
        if want not in have:
            args += ["-add_rpath", want]
        plan[a] = args
    if not any(plan.values()):
        return False
    if len(plan) == 1 or all(v == next(iter(plan.values())) for v in plan.values()):
        run("install_name_tool", *next(iter(plan.values())), path)
        return True
    tmp = tempfile.mkdtemp()
    try:
        slices = []
        for a, args in plan.items():
            s = os.path.join(tmp, a)
            run("lipo", path, "-thin", a, "-output", s)
            if args:
                run("install_name_tool", *args, s)
            slices.append(s)
        run("lipo", "-create", *slices, "-output", path)
    finally:
        shutil.rmtree(tmp)
    return True


def dep_dirs():
    """lib/ folders of the universal dependency prefixes, if set."""
    dirs = []
    for var in ("CLAMAV_ROOT", "OPENSSL_ROOT", "YARA_ROOT", "KTR_DEPS"):
        v = os.environ.get(var)
        if v and os.path.isdir(os.path.join(v, "lib")):
            d = os.path.realpath(os.path.join(v, "lib"))
            if d not in dirs:
                dirs.append(d)
    return dirs


def resolve(name, binary, exe_dir):
    """Finds the file behind an install name: the universal dependency prefix
    first, then as dyld would for this binary."""
    base = os.path.basename(name)
    cands = [os.path.join(d, base) for d in dep_dirs()]
    loader = os.path.dirname(binary)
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
    need_archs = set(archs(roots[0]))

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
                # -change edits every slice that has this name; others are left alone.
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
        if fix_rpaths(binary, want):
            touched.add(binary)

    for t in sorted(touched):
        run("codesign", "--force", "--sign", "-", t)

    bad = []
    for binary in sorted(seen):
        have = archs(binary)
        missing = need_archs - set(have)
        if missing:
            bad.append(f"{binary}: only {' '.join(have)} (missing {' '.join(sorted(missing))})")
        for a in have:
            for name in deps_of(binary, a):
                if not is_system(name) and not name.startswith("@rpath/"):
                    bad.append(f"{binary} [{a}]: {name}")
            for rp in rpaths_of(binary, a):
                if not rp.startswith("@"):
                    bad.append(f"{binary} [{a}]: rpath {rp}")
    if bad:
        print("not self-contained:\n  " + "\n  ".join(bad), file=sys.stderr)
        return 1
    print(f"relocated {len(seen) - len(roots)} libraries into "
          f"{os.path.relpath(frameworks, app)} ({' '.join(sorted(need_archs))})")
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""One number for the C++ sources. It is compiled into every library (SConstruct), so that
tools/build.py can tell whether a library in godot/bin belongs to the sources next to it."""

import hashlib
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MARK = b"osmcore-source:"


def source_id():
    files = ["build_profile.json"]
    for folder, _, names in os.walk(os.path.join(HERE, "src")):
        files += [os.path.relpath(os.path.join(folder, n), HERE) for n in names if n.endswith((".cpp", ".h"))]
    h = hashlib.sha256()
    for name in sorted(f.replace(os.sep, "/") for f in files):
        with open(os.path.join(HERE, name), "rb") as f:
            text = f.read().replace(b"\r\n", b"\n")  # git may have changed the line ends on Windows
        h.update(b"%s %d\n" % (name.encode(), len(text)) + text)
    return h.hexdigest()[:16]


def built_from(library):
    """The number a library was built from, None if it has none (older than this file)."""
    with open(library, "rb") as f:
        data = f.read()
    at = data.find(MARK)
    return data[at + len(MARK) : at + len(MARK) + 16].decode("ascii", "replace") if at >= 0 else None

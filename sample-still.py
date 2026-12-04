#!/usr/bin/python3
"""Admit one bounded raster still, then exec ImageMagick on that copy.

Stock Omarchy can point the background at a video. ImageMagick's video
delegate runs ffmpeg, and ffmpeg's temporary output is not covered by
-limit disk. This process is the gate: it reads at most 64MiB from one
regular file, keeps only a still signature decoded in-process, and never
execs magick otherwise.

magick is given a private memfd, not the original path, so a later replace
of that path is not what gets decoded. PATH and MAGICK_CONFIGURE_PATH are
replaced so a delegate name cannot resolve and a home delegates.xml is not
loaded.
"""

import os
import stat
import sys

MAX_BYTES = 64 * 1024 * 1024
# /usr/lib is root-owned. This name does not exist, so the user cannot
# plant ffmpeg, dwebp, or another delegate there.
DELEGATE_PATH = "/usr/lib/bar-glow-no-delegates"
CONFIGURE_PATH = "/etc/ImageMagick-7/"
MAGICK = "/usr/bin/magick"
STILL_TOKEN = "@still"


def refuse():
    sys.stderr.write("bar-glow: not a bounded still\n")
    return 1


def is_bmp(header):
    # "BM" alone matches too many files. Require a known DIB header size.
    if not header.startswith(b"BM") or len(header) < 18:
        return False
    dib = int.from_bytes(header[14:18], "little")
    return dib in (12, 40, 52, 56, 64, 108, 124)


def is_still(header):
    if len(header) < 12:
        return False
    if header.startswith(b"\xff\xd8\xff"):
        return True
    if header.startswith(b"\x89PNG\r\n\x1a\n"):
        return True
    if header.startswith((b"GIF87a", b"GIF89a")):
        return True
    if header.startswith((b"II*\x00", b"MM\x00*")):
        return True
    if header.startswith(b"RIFF") and header[8:12] == b"WEBP":
        return True
    return is_bmp(header)


def read_into(fd, size):
    blob = bytearray()
    while len(blob) < size:
        chunk = os.read(fd, size - len(blob))
        if not chunk:
            break
        blob += chunk
    return bytes(blob)


def write_all(fd, blob):
    view = memoryview(blob)
    while view:
        wrote = os.write(fd, view)
        if wrote <= 0:
            raise OSError("short write")
        view = view[wrote:]


def command_ok(cmd):
    if not cmd or len(cmd) > 40 or cmd[0] != MAGICK:
        return False
    if cmd.count(STILL_TOKEN) != 1:
        return False
    for arg in cmd:
        if not arg or len(arg) > 200:
            return False
        if any(ch in arg for ch in "\r\n\0"):
            return False
    return True


def admit(path):
    if not path or len(path) > 4096 or not path.startswith("/") or "\n" in path or "\r" in path:
        return None
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_size <= 0 or info.st_size > MAX_BYTES:
            return None
        os.set_blocking(fd, True)
        header = read_into(fd, 32)
        if not is_still(header):
            return None
        rest_cap = MAX_BYTES - len(header)
        rest = read_into(fd, rest_cap + 1)
        if len(rest) > rest_cap:
            return None
        mem = os.memfd_create("still", 0)
        try:
            write_all(mem, header)
            write_all(mem, rest)
            os.lseek(mem, 0, os.SEEK_SET)
        except BaseException:
            os.close(mem)
            raise
        return mem
    finally:
        os.close(fd)


def main(argv):
    if len(argv) < 5 or argv[1] != "--":
        return refuse()
    cmd = argv[3:]
    if not command_ok(cmd):
        return refuse()
    mem = admit(argv[2])
    if mem is None:
        return refuse()
    try:
        if mem != 3:
            os.dup2(mem, 3)
            os.close(mem)
            mem = 3
        os.set_inheritable(3, True)
        cmd = ["/proc/self/fd/3" if arg == STILL_TOKEN else arg for arg in cmd]
        env = {
            "PATH": DELEGATE_PATH,
            "HOME": "/var/empty",
            "LC_ALL": "C",
            "TMPDIR": "/tmp",
            "MAGICK_CONFIGURE_PATH": CONFIGURE_PATH,
        }
        os.execve(MAGICK, cmd, env)
    except OSError:
        return refuse()
    return refuse()


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except OSError:
        sys.exit(refuse())

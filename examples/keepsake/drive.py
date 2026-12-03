#!/usr/bin/env python3
"""Drive Keepsake on a real pseudo-terminal. Not a library dependency."""

import os
import pty
import select
import signal
import struct
import sys
import termios
import fcntl


def _winsize(fd):
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 100, 0, 0))


class After:
    """Rewrite a file, then send reply. Used when the archive must already exist."""

    def __init__(self, path, text, reply):
        self.path = path
        self.text = text
        self.reply = reply


class SignalChild:
    """Signal the foreground child. The wrapper is the session leader."""

    def __init__(self, sig):
        self.sig = sig


def run(argv, env, steps, limit=25):
    """steps: list of (needle, reply or None). reply None waits for exit."""
    pid, master = pty.fork()
    if pid == 0:
        _winsize(0)
        os.execvpe(argv[0], argv, env)
    os.set_blocking(master, False)
    text = ""
    cursor = 0
    pending = list(steps)
    deadline = limit
    status = None
    while status is None:
        if deadline < 0:
            os.kill(pid, 9)
            raise SystemExit("pty timed out\n" + text)
        ready, _, _ = select.select([master], [], [], 0.2)
        deadline -= 0.2
        if ready:
            try:
                chunk = os.read(master, 65536)
            except OSError:
                chunk = b""
            if chunk:
                text += chunk.decode("utf-8", "replace")
                deadline = limit
        while pending:
            found = text.find(pending[0][0], cursor)
            if found < 0:
                break
            needle, reply = pending.pop(0)
            cursor = found + len(needle)
            if isinstance(reply, SignalChild):
                child = pid
                child_path = f"/proc/{pid}/task/{pid}/children"
                try:
                    kids = open(child_path, encoding="ascii").read().split()
                except OSError:
                    kids = []
                if kids:
                    child = int(kids[0])
                os.kill(child, reply.sig)
            elif isinstance(reply, After):
                with open(reply.path, "w", encoding="utf-8") as handle:
                    handle.write(reply.text)
                if reply.reply:
                    os.write(master, reply.reply)
            elif isinstance(reply, int):
                os.kill(pid, reply)
            elif reply is not None:
                os.write(master, reply)
        waited, code = os.waitpid(pid, os.WNOHANG)
        if waited:
            status = os.waitstatus_to_exitcode(code)
    while True:
        try:
            chunk = os.read(master, 65536)
        except OSError:
            break
        if not chunk:
            break
        text += chunk.decode("utf-8", "replace")
    os.close(master)
    missing = [needle for needle, _ in pending]
    return status, text, missing


def main():
    mode = sys.argv[1]
    interp = sys.argv[2]
    script = sys.argv[3]
    home = sys.argv[4]
    env = os.environ.copy()
    env["KEEPSAKE_HOME"] = home
    env["TERM"] = "xterm-256color"
    env["COLUMNS"] = "100"
    env["LINES"] = "40"
    wrapper = sys.argv[5]
    argv = [interp, wrapper, interp, script]
    if mode == "happy":
        steps = [
            ("Choice:", b"9\n"),
            ("Invalid selection.", b""),
            ("Choice:", b"1\n"),
            ("Archive name", b"bad/name\n"),
            ("invalid archive name", b""),
            ("Archive name", b"notes\n"),
            ("Choice:", b"2\n"),
            ("Archive name", b"notes\n"),
            ("alpha.txt", b""),
            ("Choice:", After(os.path.join(home, "src", "alpha.txt"), "changed\n", b"1\n")),
            ("Archive name", b"notes\n"),
            ("Replace notes?", b"n"),
            ("Choice:", b"3\n"),
        ]
    elif mode == "cancel":
        steps = [("Choice:", b"\x03")]
    elif mode == "fail":
        steps = [
            ("Choice:", b"1\n"),
            ("Archive name", b"notes\n"),
        ]
    elif mode == "interrupt":
        steps = [("Notes", SignalChild(signal.SIGINT))]
    else:
        raise SystemExit(f"unknown mode {mode}")
    # Empty replies only advance the needle; do not write.
    cooked = []
    for needle, reply in steps:
        cooked.append((needle, None if reply == b"" else reply))
    status, text, missing = run(argv, env, cooked)
    sys.stdout.write(text)
    if missing:
        raise SystemExit(f"missing {missing!r} status {status}")
    raise SystemExit(status)


if __name__ == "__main__":
    main()

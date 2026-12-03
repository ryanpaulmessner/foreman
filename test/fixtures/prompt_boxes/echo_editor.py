"""Tiny terminal editor for transport tests, not a Claude parser fixture.

Redraws the prompt after each byte and writes the submitted line to a file.
The real-client proofs live in the build evidence directory.
"""
import os
import subprocess
import sys
import tty
from pathlib import Path

output, socket, ready, submitted = sys.argv[1:]
tty.setraw(sys.stdin.fileno())
text = bytearray()


def signal(channel):
    if channel != "-":
        subprocess.run(["tmux", "-S" if socket.startswith("/") else "-L", socket, "wait-for", "-S", channel], check=True)


def render():
    os.write(1, "\x1b[H\x1b[2J\x1b[0m───\r\n\x1b[32m❯ ".encode() + text + "\r\n───\r\n".encode())


render()
signal(ready)
while True:
    key = os.read(0, 1)
    if not key:
        break
    if key in (b"\r", b"\n"):
        Path(output).write_bytes(text)
        text.clear()
        render()
        signal(submitted)
        if os.environ.get("ECHO_EDITOR_ONCE") == "1":
            break
    else:
        text.extend(key)
        render()

"""Liveness probe for the OnionBalance frontend.

The frontend runs tor, onionbalance and vanguards under supervisord, but the
probe used to look only at tor's bootstrap phase. OnionBalance could exhaust its
restarts and stay dead while the container reported healthy, and the published
descriptor would quietly go stale until the service disappeared.

Processes are read straight from /proc rather than asked of supervisorctl: that
needs an [rpcinterface] factory, which supervisor 4.3 resolves through
pkg_resources, which would mean shipping setuptools in a production image.
"""

import sys
from pathlib import Path

from get_tor_connection_status import is_tor_ready

EXPECTED_PROGRAMS = ("tor", "onionbalance", "vanguards")


def running_programs() -> set:
    """
    Collect the program names currently running in this container.

    Both argv[0] and argv[1] are considered, because the venv console scripts
    appear as "/venv/bin/python /venv/bin/vanguards". Only basenames are used,
    so a path such as /etc/tor/torrc cannot be mistaken for the tor binary.

    Returns:
        set: basenames of the running programs.
    """
    names = set()

    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            raw = (entry / "cmdline").read_bytes()
        except OSError:
            continue  # the process exited while we were looking at it

        argv = [part for part in raw.split(b"\0") if part]
        for part in argv[:2]:
            names.add(Path(part.decode(errors="replace")).name)

    return names


def all_programs_running() -> bool:
    """
    Check that every expected program has a live process.

    Returns:
        bool: True if all of them are running, False otherwise.
    """
    running = running_programs()
    missing = [name for name in EXPECTED_PROGRAMS if name not in running]

    for name in EXPECTED_PROGRAMS:
        print(f"Program {name}: {'running' if name in running else 'MISSING'}")

    return not missing


if __name__ == "__main__":
    if is_tor_ready() and all_programs_running():
        print("Frontend is fully operational.")
        sys.exit(0)  # (healthy)
    else:
        print("Frontend is not fully operational.")
        sys.exit(1)  # (unhealthy)

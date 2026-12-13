"""Lance le parcours de rendu et complète les mesures Godot avec les compteurs du processus macOS."""

import ctypes
import os
from pathlib import Path
import subprocess
import sys
import tempfile


class Usage(ctypes.Structure):
    """rusage_info_v2 du SDK macOS (sys/resource.h), compteurs cumulés depuis le lancement."""

    _fields_ = [
        ("uuid", ctypes.c_uint8 * 16),
        ("times_and_wakeups", ctypes.c_uint64 * 4),
        ("pageins", ctypes.c_uint64),
        ("wired", ctypes.c_uint64),
        ("resident", ctypes.c_uint64),
        ("footprint", ctypes.c_uint64),
        ("timestamps_and_children", ctypes.c_uint64 * 8),
        ("read", ctypes.c_uint64),
        ("written", ctypes.c_uint64),
    ]


def profile(directory):
    usage = Usage()
    sample = ctypes.CDLL("/usr/lib/libproc.dylib", use_errno=True).proc_pid_rusage
    godot = os.environ.get("GODOT_BIN", "/Applications/Godot.app/Contents/MacOS/Godot")
    command = [
        godot, "--verbose", "--log-file", str(Path(directory) / "godot.log"),
        "--resolution", "960x540", "--disable-vsync", "--fixed-fps", "30",
        "--audio-driver", "Dummy", "--script", "res://tests/streaming_profile.gd",
        "--", *sys.argv[1:],
    ]
    loaded = 0
    started = False
    failed = False
    with subprocess.Popen(command, cwd=Path(__file__).resolve().parents[1], text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as process:
        for line in process.stdout:
            if line.startswith("Memory "):
                started = True
                if sample(process.pid, 2, ctypes.byref(usage)) != 0:
                    print("Échantillon macOS indisponible", ctypes.get_errno(), file=sys.stderr)
                    failed = True
                else:
                    line = (f"{line.rstrip()} rss {usage.resident} footprint {usage.footprint}"
                            f" read {usage.read} written {usage.written} pageins {usage.pageins}\n")
            if started and line.startswith("Loading resource:"):
                loaded += 1
            if line.startswith(("ERROR:", "SCRIPT ERROR:")):
                failed = True
            if started or line.startswith(("Godot Engine", "OpenGL API", "Garage ", "ERROR:", "SCRIPT ERROR:")):
                print(line, end="", flush=True)
        print("Chargements Godot signalés après le garage", loaded)
        return process.wait() or int(failed or not started)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="bs4-profile-") as directory:
        sys.exit(profile(directory))

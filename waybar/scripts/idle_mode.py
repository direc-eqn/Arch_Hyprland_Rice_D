#!/usr/bin/env python3
"""Share one idle policy between Waybar and Hypridle for this Hyprland session."""
import fcntl
import json
import os
from pathlib import Path
import select
import subprocess
import sys


POWER = Path("/sys/class/power_supply")
ICONS = {"auto": "󰾪", "awake": "󰅶", "screen": "󰶐"}


def plugged_in():
    # A full battery may report "Not charging". Check the adapter itself.
    for supply in POWER.glob("*"):
        try:
            if (supply / "type").read_text().strip() not in {"Mains", "USB_PD", "USB_PD_DRP"}:
                continue
            scope = supply / "scope"
            if scope.exists() and scope.read_text().strip() != "System":
                continue
            if (supply / "online").read_text().strip() == "1":
                return True
        except OSError:
            continue  # An adapter may disappear while being read.
    return False


def mode(action=None):
    # One file per compositor, shared by every monitor and cleared at logout.
    directory = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
    with (directory / "idle-mode").open("a+") as state:
        fcntl.flock(state, fcntl.LOCK_EX)
        state.seek(0)
        saved = state.read().strip()
        ac = plugged_in()
        current = saved if saved in ICONS else "auto"
        if current == "screen" and not ac:
            current = "auto"
        if action == "toggle":
            current = "awake" if current == "auto" else "auto"
        elif action == "screen" and ac:
            current = "auto" if current == "screen" else "screen"
        elif action == "cancel-screen" and current == "screen":
            current = "auto"
        if current != saved:
            state.truncate(0)
            state.write(current)
    return current, ac


def status(current, ac):
    if current == "screen":
        tooltip = ("Screen off · awake on AC power\n"
                   "Click to restore automatic sleep · unplugging also restores it")
    else:
        tooltip = ("Stay awake · click to allow idle lock and sleep" if current == "awake"
                   else "Automatic lock and sleep · click to stay awake")
        tooltip += ("\nRight-click to lock, turn off the screen and stay awake" if ac
                    else "\nPlug in the power adapter to use Screen off")
    return {"text": ICONS[current], "class": current, "tooltip": tooltip}


def watch():
    # Stop with Waybar even when there is no new output to write.
    pipe = select.poll()
    pipe.register(sys.stdout, 0)
    last = None
    while True:
        info = status(*mode())
        if info != last:
            print(json.dumps(info, ensure_ascii=False), flush=True)
            last = info
        if pipe.poll(1000):
            return


def notify(message):
    subprocess.run(["notify-send", "Screen off", message], timeout=3)


def main(action):
    if action == "watch":
        return watch()
    current, ac = mode(action)
    if action == "inhibit-display":
        return int(current != "awake")
    if action == "inhibit-suspend":
        return int(current == "auto")
    if action == "screen" and not ac:
        notify("Plug in the power adapter to use this mode.")
    elif current == "screen" and action in ("screen", "locked"):
        # Hypridle calls 'locked' only after the compositor confirms the lock.
        if action == "screen":
            command = ["loginctl", "lock-session"]
            if os.environ.get("XDG_SESSION_ID"):
                command.append(os.environ["XDG_SESSION_ID"])
        else:
            command = ["hyprctl", "dispatch", 'hl.dsp.dpms({action = "off"})']
        try:
            subprocess.run(command, check=True, timeout=3)
        except (OSError, subprocess.SubprocessError):
            mode("cancel-screen")
            notify("Could not lock or turn off the display. Automatic sleep restored.")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))

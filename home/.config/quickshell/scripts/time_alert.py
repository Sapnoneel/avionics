#!/usr/bin/env python3
"""time_alert.py - alert helper for the clock/calendar daemon

usage: time_alert.py alarm|reminder <title> [body]
prints the result on stdout: alarm -> snooze|stop, reminder -> snooze|dismiss
"""
import json
import os
import subprocess
import sys
import threading
import time

STATE_DIR = os.path.join(os.environ.get("XDG_STATE_HOME", os.path.expanduser("~/.local/state")), "rice-time")
SETTINGS_FILE = os.path.join(STATE_DIR, "settings.json")

DEFAULTS = {
    "snooze_min": 5,
    "sound_enabled": True,
    "sound_file": "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga",
    "sound_max_s": 60,
    "alert_max_s": 600,
    "notice_file": "/usr/share/sounds/freedesktop/stereo/complete.oga",
}

def load_settings():
    s = dict(DEFAULTS)
    try:
        with open(SETTINGS_FILE) as f:
            data = json.load(f)
        if isinstance(data, dict):
            for k, default in DEFAULTS.items():
                if k in data and type(data[k]) is type(default):
                    s[k] = data[k]
    except (OSError, ValueError):
        pass
    return s

class SoundLoop:
    """Plays the sound file over and over until stop() or max_s"""
    def __init__(self, path, max_s):
        self.path = path
        self.max_s = max_s
        self._stop = threading.Event()
        self._proc = None

    def start(self):
        if not os.path.exists(self.path):
            return
        threading.Thread(target=self._run, daemon=True).start()

    def _run(self):
        t0 = time.monotonic()
        while not self._stop.is_set() and time.monotonic() - t0 < self.max_s:
            try:
                self._proc = subprocess.Popen(
                    ["pw-play", self.path],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
            except OSError:
                return
            while self._proc.poll() is None:
                if self._stop.is_set() or time.monotonic() - t0 >= self.max_s:
                    self._proc.terminate()
                    break
                time.sleep(0.1)
            self._stop.wait(1.0)

    def stop(self):
        self._stop.set()
        p = self._proc
        if p is not None and p.poll() is None:
            try:
                p.terminate()
            except OSError:
                pass

def notify(title, body, urgency, actions, wait_s):
    """Shows a anotification and blocks until an action is clicked
    Returns the action key, or "" when dismissed / closed / timed out"""
    cmd = ["notify-send", "-a", "Clock", "-u", urgency]
    for key, label in actions:
        cmd += ["-A", "%s=%s" % (key, label)]
    cmd += ["-w", "--", title, body]
    try:
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    except OSError:
        return ""
    try:
        out, _ = p.communicate(timeout=wait_s)
    except subprocess.TimeoutExpired:
        p.kill()
        p.communicate()
        return ""
    return out.strip()

def fire_alarm(title, body, s):
    sound = SoundLoop(s["sound_file"], s["sound_max_s"])
    if s["sound_enabled"]:
        sound.start()
    actions = [
        ("snooze", "Snooze %d min" % s["snooze_min"]),
        ("mute", "Mute"),
        ("stop", "Stop"),
    ]
    try:
        while True:
            key = notify(title, body, "critical", actions, s["alert_max_s"])
            if key == "mute":
                sound.stop()
                actions = [a for a in actions if a[0] != "mute"]
                continue
            if key == "snooze":
                return "snooze"
            return "stop"
    finally:
        sound.stop()

def fire_reminder(title, body, s):
    actions = [
        ("snooze", "Snooze %d min" % s["snooze_min"]),
    ]
    key = notify(title, body, "normal", actions, s["alert_max_s"])
    return "snooze" if key == "snooze" else "dismiss"

def fire_notice(title, body, s):
    """Plain notification with a short chime (pomodoro phase changes)"""
    if s["sound_enabled"] and os.path.exists(s["notice_file"]):
        try:
            subprocess.Popen(
                ["pw-play", s["notice_file"]],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except OSError:
            pass
    notify(title, body, "normal", [], s["alert_max_s"])
    return "dismiss"

def main(argv):
    if len(argv) < 3 or argv[1] not in ("alarm", "reminder", "notice"):
        print("usage: time_alert.py alarm|reminder|notice <title> [body]", file=sys.stderr)
        return 2
    title = argv[2]
    body = argv[3] if len(argv) > 3 else ""
    s = load_settings()
    try:
        if argv[1] == "alarm":
            print(fire_alarm(title, body, s))
        elif argv[1] == "notice":
            print(fire_notice(title, body, s))
        else:
            print(fire_reminder(title, body, s))
    except KeyboardInterrupt:
        pass
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv))
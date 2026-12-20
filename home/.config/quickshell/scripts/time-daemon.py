#!/usr/bin/env python3
"""time-daemon.py - fires event reminders

usage: time-daemon.py run        #the daemon (single instance)
       time-daemon.py upcoming   #next reminder fire times, fires nothing
"""
import datetime as dt
import fcntl
import json
import os
import signal
import subprocess
import sys
import threading
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import time_alert     #noqa: E402

STATE_DIR = time_alert.STATE_DIR
EVENTS_FILE = os.path.join(STATE_DIR, "events.json")
STATE_FILE = os.path.join(STATE_DIR, "daemon-state.json")
LOCK_FILE = os.path.join(STATE_DIR, "daemon.lock")
TIMERS_FILE = os.path.join(STATE_DIR, "timers.json")
TIMERS_SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "time-timers.sh")
ALARMS_FILE = os.path.join(STATE_DIR, "alarms.json")
ALARMS_SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "time-alarms.sh")
POMO_FILE = os.path.join(STATE_DIR, "pomodoro.json")
POMO_SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "time-pomodoro.sh")

LATE_S = 300          #an event still deserves its reminder up to 5 mins after its start
KEEP_S = 7 * 86400    #forget fired keys after a week
ALARM_LATE_S = 1800   #an alarm still rings up to 30min late (machine wad asleep)

#--- events --------------------------------------
def load_events():
    try:
        with open(EVENTS_FILE) as f:
            data = json.load(f)
        return data if isinstance(data, list) else []
    except (OSError, ValueError):
        return []

class EventCache:
    """Re-reads events.json only when the file changes"""
    def __init__(self):
        self.mtime = None
        self.events = []

    def get(self):
        try:
            m = os.stat(EVENTS_FILE).st_mtime_ns
        except OSError:
            return []
        if m != self.mtime:
            self.mtime = m
            self.events = load_events()
        return self.events

def occurs_on(e, day):
    try:
        start = dt.date.fromisoformat(e["date"])
    except (KeyError, ValueError, TypeError):
        return False
    if day < start:
        return False
    rep = e.get("repeat", "none")
    if rep == "daily":
        return True
    if rep == "weekly":
        return day.weekday() == start.weekday()
    if rep == "monthly":
        return day.day == start.day
    if rep == "yearly":
        return (day.month, day.day) == (start.month, start.day)
    return day == start

def occurrences(e, now, days_ahead=2):
    """Start datetimes of timed event e around now (yesterday .. days_ahead)"""
    t = e.get("time", "")
    if not t:
        return []
    try:
        hh, mm = int(t[:2]), int(t[3:5])
    except ValueError:
        return []
    out = []
    for off in range(-1, days_ahead + 1):
        day = now.date() + dt.timedelta(days=off)
        if occurs_on(e, day):
            out.append(dt.datetime.combine(day, dt.time(hh, mm)))
    return out

def remind_of(e):
    r = e.get("remind", -1)
    return r if isinstance(r, int) and not isinstance(r, bool) and r >= 0 else None

def lead_text(remind):
    if remind == 0:
        return "Starting now"
    if remind % 1440 == 0:
        n = remind // 1440
        return "In %d day%s" % (n, "" if n == 1 else "s")
    if remind % 60 == 0:
        n = remind // 60
        return "In %d hour%s" % (n, "" if n == 1 else "s")
    return "In %d min" % remind

def make_body(e, start, remind):
    when = start.strftime("%H:%M") if remind < 1440 else start.strftime("%a %d %b, %H:%M")
    body = "%s  (%s)" % (lead_text(remind), when)
    note = (e.get("note") or "").strip()
    if note:
        body += "\n" + note
    return body

def due_reminders(events, now):
    for e in events:
        remind = remind_of(e)
        if remind is None or not e.get("id") or not e.get("title"):
            continue
        for start in occurrences(e, now):
            fire = start - dt.timedelta(minutes=remind)
            if fire <= now < start + dt.timedelta(seconds=LATE_S):
                yield {
                    "key": "%s|%s" % (e["id"], start.strftime("%Y-%m-%dT%H:%M")),
                    "kind": "reminder",
                    "title": e["title"],
                    "body": make_body(e, start, remind),
                }

#--- timers / quick reminders ---------------------------------
class TimerCache:
    """Re-reads timers.json only when the file changed"""
    def __init__(self):
        self.mtime = None
        self.timers = []

    def get(self):
        try:
            m = os.stat(TIMERS_FILE).st_mtime_ns
        except OSError:
            return []
        if m != self.mtime:
            self.mtime = m
            try:
                with open(TIMERS_FILE) as f:
                    data = json.load(f)
                self.timers = data if isinstance(data, list) else []
            except (OSError, ValueError):
                self.timers = []
        return self.timers

def fmt_dur(sec):
    sec = int(sec)
    h, rem = divmod(sec, 3600)
    m, s = divmod(rem, 60)
    parts = []
    if h:
        parts.append("%dh" % h)
    if m:
        parts.append("%dm" % m)
    if s and not h:
        parts.append("%ds" % s)
    return " ".join(parts) or "0s"

def due_timers(timers, now_ts):
    for t in timers:
        if t.get("state") != "running" or not t.get("id"):
            continue
        end = t.get("end")
        if not isinstance(end, (int, float)) or end > now_ts:
            continue
        late = now_ts - end
        label = t.get("label") or "Timer"
        ended = dt.datetime.fromtimestamp(end).strftime("%H:%M")
        if t.get("kind") == "reminder":
            kind = "reminder"
            body = "Quick reminder" if late < 60 else "Missed - was due %s" % ended
        elif late > 600:
            kind = "reminder"
            body = "Missed - timer ended %s" % ended
        else:
            kind = "alarm"
            body = "Time's up (%s)" % fmt_dur(t.get("duration", 0))
        yield {
            "key": "timer:%s" % t["id"],
            "kind": kind,
            "title": label,
            "body": body,
            "timer_id": t["id"],
        }

def remove_timer(timer_id):
    try:
        subprocess.run(
            [TIMERS_SCRIPT, "delete", str(timer_id)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=5,
        )
    except (OSError, subprocess.SubprocessError):
        pass

#--- alarms ----------------------------------------------------
class JsonFileCache:
    """Re-reads a JSON list file only when it changed"""
    def __init__(self, path):
        self.path = path
        self.mtime = None
        self.items = []

    def get(self):
        try:
            m = os.stat(self.path).st_mtime_ns
        except OSError:
            return []
        if m != self.mtime:
            self.mtime = m
            try:
                with open(self.path) as f:
                    data = json.load(f)
                self.items = data if isinstance(data, list) else []
            except (OSError, ValueError):
                self.items = []
        return self.items

def alarm_candidates(a, now):
    """Datetimes this alarm may be due around now"""
    t = a.get("time", "")
    try:
        hh, mm = int(t[:2]), int(t[3:5])
    except (ValueError, TypeError):
        return []
    days = a.get("days") or []
    out = []
    if not days:
        try:
            d = dt.date.fromisoformat(a.get("date", ""))
        except (ValueError, TypeError):
            return []
        out.append(dt.datetime.combine(d, dt.time(hh, mm)))
    else:
        for off in (-1, 0):
            day = now.date() + dt.timedelta(days=off)
            if (day.weekday() + 1) % 7 in days:       #file uses 0=Sun .. 6=Sat
                out.append(dt.datetime.combine(day, dt.time(hh, mm)))
    return out

def due_alarms(alarms, now):
    for a in alarms:
        if not a.get("enabled") or not a.get("id"):
            continue
        for start in alarm_candidates(a, now):
            if start <= now < start + dt.timedelta(seconds=ALARM_LATE_S):
                yield {
                    "key": "alarm:%s|%s" %(a["id"], start.strftime("%Y-%m-%dT%H:%M")),
                    "kind": "alarm",
                    "title": a.get("label") or "Alarm",
                    "body": start.strftime("%H:%M"),
                    "alarm_id": a["id"],
                    "once": not (a.get("days") or []),
                }

def stale_oneshots(alarms, now):
    """Enabled one-shot alarms whose time passed beyond the late window"""
    for a in alarms:
        if a.get("enabled") and a.get("id") and not (a.get("days") or []):
            for start in alarm_candidates(a, now):
                if now >= start + dt.timedelta(seconds=ALARM_LATE_S):
                    yield a["id"]

def set_alarm_off(alarm_id):
    try:
        subprocess.run(
            [ALARMS_SCRIPT, "set", str(alarm_id), "off"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=5,
        )
    except (OSError, subprocess.SubprocessError):
        pass

#--- pomodoro --------------------------------------------------
class PomoCache:
    """Re-reads pomodoro.json only when the file changed"""
    def __init__(self):
        self.mtime = None
        self.state = {}

    def get(self):
        try:
            m = os.stat(POMO_FILE).st_mtime_ns
        except OSError:
            return {}
        if m != self.mtime:
            self.mtime = m
            try:
                with open(POMO_FILE) as f:
                    data = json.load(f)
                self.state = data if isinstance(data, dict) else {}
            except (OSError, ValueError):
                self.state = {}
        return self.state

def pomodoro_due(p, now_ts):
    end = p.get("end")
    return p.get("state") == "running" and isinstance(end, (int, float)) and end <= now_ts

def pomodoro_item(p):
    phase = p.get("phase")
    done = int(p.get("sessions", 0))
    every = int(p.get("every", 4)) or 4
    key = "pomo:%s|%d" % (phase, int(p["end"]))
    if phase == "focus":
        long_break = (done + 1) % every == 0
        mins = int(p.get("long_min", 15) if long_break else p.get("short_min", 5))
        title = "Focus complete"
        body = "Session %d done - take a %d min %s break" % (done + 1, mins, "long" if long_break else "short")
    else:
        title = "Break over"
        body = "Time to focus - session %d" % (done + 1)
    if not p.get("auto", True):
        body += "\nStart the next phase from the panel"
    return {"key": key, "kind": "notice", "title": title, "body": body}

def pomodoro_finish():
    try:
        subprocess.run(
            [POMO_SCRIPT, "finish"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=5,
        )
    except (OSError, subprocess.SubprocessError):
        pass

#--- persistent state ------------------------------------------
class State:
    def __init__(self):
        self.lock = threading.Lock()
        self.fired = {}          #key -> epoch it fired
        self.snoozed = []        #[{"due", "key", "kind", "title", "body"}]
        try:
            with open(STATE_FILE) as f:
                data = json.load(f)
            self.fired = dict(data.get("fired", {}))
            self.snoozed = list(data.get("snoozed", []))
        except (OSError, ValueError, AttributeError, TypeError):
            pass

    def _save(self):
        tmp = STATE_FILE + ".tmp"
        with open(tmp, "w") as f:
            json.dump({"fired": self.fired, "snoozed": self.snoozed}, f)
        os.replace(tmp, STATE_FILE)

    def claim(self, key, ts):
        """True the first time a key is seen (and records it), False afterwards"""
        with self.lock:
            if key in self.fired:
                return False
            self.fired[key] = ts
            self._save()
            return True

    def add_snooze(self, item):
        with self.lock:
            self.snoozed.append(item)
            self._save()

    def pop_due_snoozes(self, ts):
        with self.lock:
            due = [x for x in self.snoozed if x.get("due", 0) <= ts]
            if due:
                self.snoozed = [x for x in self.snoozed if x not in due]
                self._save()
            return due

    def prune(self, ts):
        with self.lock:
            self.fired = {k: v for k, v in self.fired.items() if ts - v < KEEP_S}
            self._save()

#--- firing ---------------------------------------------------
def alert_worker(state, item):
    s = time_alert.load_settings()
    if item["kind"] == "alarm":
        result = time_alert.fire_alarm(item["title"], item["body"], s)
    elif item["kind"] == "notice":
        result = time_alert.fire_notice(item["title"], item["body"], s)
    else:
        result = time_alert.fire_reminder(item["title"], item["body"], s)

def spawn(state, item):
    print("FIRE|%s|%s" % (item["kind"], item["title"]), flush=True)
    threading.Thread(target=alert_worker, args=(state, item), daemon=True).start()

def run():
    os.makedirs(STATE_DIR, exist_ok=True)
    lock_fd = open(LOCK_FILE, "w")
    try:
        fcntl.flock(lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        print("time-daemon: already running", file=sys.stderr)
        return 1
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    ppid0 = os.getppid()         #exit when whoever launched us goes away

    state = State()
    events = EventCache()
    timers = TimerCache()
    alarms = JsonFileCache(ALARMS_FILE)
    pomodoro = PomoCache()
    last_prune = 0.0
    print("READY", flush=True)
    while True:
        if os.getppid() != ppid0:
            print("time-daemon: parent gone, exiting", flush=True)
            return 0
        now = dt.datetime.now()
        now_ts = time.time()
        for item in due_reminders(events.get(), now):
            if state.claim(item["key"], now_ts):
                spawn(state, item)
        for item in state.pop_due_snoozes(now_ts):
            spawn(state, item)
        for item in due_timers(timers.get(), now_ts):
            if state.claim(item["key"], now_ts):
                spawn(state, item)
            remove_timer(item["timer_id"])
        alarm_list = alarms.get()
        for item in due_alarms(alarm_list, now):
            if state.claim(item["key"], now_ts):
                spawn(state, item)
            if item["once"]:
                set_alarm_off(item["alarm_id"])
        for alarm_id in stale_oneshots(alarm_list, now):
            set_alarm_off(alarm_id)
        pomo = pomodoro.get()
        if pomodoro_due(pomo, now_ts):
            item = pomodoro_item(pomo)
            if state.claim(item["key"], now_ts):
                spawn(state, item)
            pomodoro_finish()
        if now_ts - last_prune > 3600:
            state.prune(now_ts)
            last_prune = now_ts
        time.sleep(1)

def upcoming():
    now = dt.datetime.now()
    rows = []
    for e in load_events():
        remind = remind_of(e)
        if remind is None:
            continue
        for start in occurrences(e, now, 4):
            fire = start - dt.timedelta(minutes=remind)
            if fire >= now:
                rows.append((fire, start, e.get("title", "")))
    rows.sort()
    if not rows:
        print("no upcoming reminders")
    for fire, start, title in rows[:15]:
        print("%s  (event %s)  %s" % (fire.strftime("%a %Y-%m-%d %H:%M"), start.strftime("%H:%M"), title))

def main(argv):
    cmd = argv[1] if len(argv) > 1 else ""
    try:
        if cmd == "run":
            return run()
        if cmd == "upcoming":
            upcoming()
            return 0
    except KeyboardInterrupt:
        return 0
    print("usage: time-daemon.py run | upcoming", file=sys.stderr)
    return 2

if __name__ == "__main__":
    sys.exit(main(sys.argv))
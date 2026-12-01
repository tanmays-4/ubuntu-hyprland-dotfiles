#!/usr/bin/env python3
# Prints a JSON snapshot of running processes for the Task Manager.
import glob, json, os, pwd, shlex, subprocess, time

PAGE = os.sysconf("SC_PAGE_SIZE")
ME = os.getuid()
SKIP = {"sh", "bash", "zsh", "fish", "python3", "python", "env", "qs", "quickshell", "Hyprland"}

def cpu_times():
    with open("/proc/stat") as f:
        v = list(map(int, f.readline().split()[1:]))
    return sum(v), v[3] + v[4]

def snapshot():
    out = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open(f"/proc/{d}/stat") as f:
                s = f.read()
            l, r = s.find("("), s.rfind(")")
            rest = s[r + 2:].split()
            with open(f"/proc/{d}/statm") as f:
                rss = int(f.read().split()[1]) * PAGE
            out[int(d)] = {
                "name": s[l + 1:r],
                "ppid": int(rest[1]),
                "t": int(rest[11]) + int(rest[12]),
                "rss": rss,
                "uid": os.stat(f"/proc/{d}").st_uid,
            }
        except (OSError, IndexError, ValueError):
            pass
    return out

users = {}
def user(uid):
    if uid not in users:
        try:
            users[uid] = pwd.getpwuid(uid).pw_name
        except KeyError:
            users[uid] = str(uid)
    return users[uid]

# installed apps: program name -> launcher id (e.g. "Discord" -> "discord")
def desktop_programs():
    progs = {}
    dirs = ["/usr/share/applications", "/var/lib/snapd/desktop/applications",
            os.path.expanduser("~/.local/share/applications")]
    for d in dirs:
        for f in glob.glob(d + "/*.desktop"):
            try:
                exe = None
                with open(f, errors="ignore") as fh:
                    for line in fh:
                        if line.startswith("Exec="):
                            exe = line[5:].strip()
                            break
                if not exe:
                    continue
                parts = [p for p in shlex.split(exe) if p != "env" and "=" not in p]
                if not parts:
                    continue
                prog = os.path.basename(parts[0])[:15]     # process names are cut to 15 chars
                progs.setdefault(prog, os.path.basename(f)[:-8])
            except Exception:
                pass
    return progs

t1, i1 = cpu_times(); a = snapshot()
time.sleep(0.6)
t2, i2 = cpu_times(); b = snapshot()
dt = max(1, t2 - t1)
for pid, p in b.items():
    prev = a.get(pid)
    p["cpu"] = 100.0 * (p["t"] - prev["t"]) / dt if prev else 0.0

mem = {}
with open("/proc/meminfo") as f:
    for line in f:
        k, v = line.split(":", 1)
        mem[k] = int(v.split()[0]) * 1024
mem_total = mem.get("MemTotal", 1)
mem_used = mem_total - mem.get("MemAvailable", 0)

children = {}
for pid, p in b.items():
    children.setdefault(p["ppid"], []).append(pid)

def subtree(pid):
    out, stack = [], [pid]
    while stack:
        q = stack.pop()
        if q in b:
            out.append(q)
        stack.extend(children.get(q, []))
    return out

def totals(pids):
    return round(sum(b[q]["cpu"] for q in pids), 1), sum(b[q]["rss"] for q in pids)

# ---- apps with windows ----
apps = {}
covered = set()
try:
    out = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True).stdout
    clients = json.loads(out or "[]")
except Exception:
    clients = []
for c in clients:
    pid = c.get("pid", -1)
    if pid <= 0 or not c.get("mapped", True):
        continue
    if pid not in apps:
        tree = subtree(pid)
        covered.update(tree)
        cpu, rss = totals(tree)
        apps[pid] = {"pid": pid, "cls": c.get("class", ""), "title": c.get("title", ""),
                     "address": c.get("address", ""), "windows": 0, "cpu": cpu, "mem": rss}
    apps[pid]["windows"] += 1

# ---- background apps (running, no window) ----
progs = desktop_programs()
bg = {}
for pid, p in sorted(b.items()):
    if p["uid"] != ME or pid in covered or p["name"] in SKIP:
        continue
    app_id = progs.get(p["name"])
    if not app_id:
        continue
    parent = b.get(p["ppid"])
    if parent and parent["name"] == p["name"]:
        continue                                     # helper of the same app
    tree = subtree(pid)
    covered.update(tree)
    cpu, rss = totals(tree)
    if app_id in bg:                                 # merge duplicates of one app
        bg[app_id]["cpu"] = round(bg[app_id]["cpu"] + cpu, 1)
        bg[app_id]["mem"] += rss
        continue
    bg[app_id] = {"pid": pid, "cls": app_id, "title": "Running in the background",
                  "address": "", "windows": 0, "cpu": cpu, "mem": rss}

with open("/proc/uptime") as f:
    uptime = float(f.read().split()[0])

print(json.dumps({
    "cpu": round(100.0 * (1 - (i2 - i1) / dt), 1),
    "memUsed": mem_used,
    "memTotal": mem_total,
    "cores": os.cpu_count(),
    "uptime": int(uptime),
    "procs": [{"pid": pid, "name": p["name"], "cpu": round(p["cpu"], 1), "mem": p["rss"],
               "user": user(p["uid"]), "mine": p["uid"] == ME}
              for pid, p in b.items() if p["rss"] > 0],
    "apps": list(apps.values()) + list(bg.values()),
}))

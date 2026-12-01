#!/usr/bin/env python3
# Prints a JSON snapshot of running processes for the Task Manager.
import json, os, pwd, subprocess, time

PAGE = os.sysconf("SC_PAGE_SIZE")
ME = os.getuid()

def cpu_times():
    with open("/proc/stat") as f:
        v = list(map(int, f.readline().split()[1:]))
    return sum(v), v[3] + v[4]          # total time, idle time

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
                "t": int(rest[11]) + int(rest[12]),   # user + system CPU time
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

# measure twice, 0.6 s apart, to get CPU usage *right now*
t1, i1 = cpu_times(); a = snapshot()
time.sleep(0.6)
t2, i2 = cpu_times(); b = snapshot()
dt = max(1, t2 - t1)
for pid, p in b.items():
    prev = a.get(pid)
    p["cpu"] = 100.0 * (p["t"] - prev["t"]) / dt if prev else 0.0

# memory
mem = {}
with open("/proc/meminfo") as f:
    for line in f:
        k, v = line.split(":", 1)
        mem[k] = int(v.split()[0]) * 1024
mem_total = mem.get("MemTotal", 1)
mem_used = mem_total - mem.get("MemAvailable", 0)

# an app's total = its process + all its child processes (e.g. every Chrome tab)
children = {}
for pid, p in b.items():
    children.setdefault(p["ppid"], []).append(pid)

def tree(pid):
    cpu, rss, stack = 0.0, 0, [pid]
    while stack:
        q = stack.pop()
        if q in b:
            cpu += b[q]["cpu"]
            rss += b[q]["rss"]
        stack.extend(children.get(q, []))
    return cpu, rss

apps = {}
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
        cpu, rss = tree(pid)
        apps[pid] = {"pid": pid, "cls": c.get("class", ""), "title": c.get("title", ""),
                     "address": c.get("address", ""), "windows": 0,
                     "cpu": round(cpu, 1), "mem": rss}
    apps[pid]["windows"] += 1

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
    "apps": list(apps.values()),
}))

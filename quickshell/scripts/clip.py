#!/usr/bin/env python3
# Lists clipboard history as JSON; saves image previews to ~/.cache/cliphist-thumbs
import json, os, re, subprocess
CACHE = os.path.expanduser("~/.cache/cliphist-thumbs")
os.makedirs(CACHE, exist_ok=True)
out = subprocess.run(["cliphist", "list"], capture_output=True).stdout.decode("utf-8", "replace")
items = []
for line in out.splitlines()[:60]:
    if "\t" not in line:
        continue
    cid, preview = line.split("\t", 1)
    item = {"id": cid, "line": line, "text": preview, "image": ""}
    m = re.match(r"\[\[ binary data .* (png|jpeg|jpg|webp|bmp|gif) (\d+)x(\d+) \]\]", preview)
    if m:
        path = f"{CACHE}/{cid}.{m.group(1)}"
        if not os.path.exists(path):
            with open(path, "wb") as f:
                subprocess.run(["cliphist", "decode"], input=line.encode(), stdout=f)
        item["image"] = path
        item["text"] = f"Image · {m.group(2)}×{m.group(3)}"
    items.append(item)
print(json.dumps(items))

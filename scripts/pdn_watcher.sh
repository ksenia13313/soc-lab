#!/usr/bin/env python3
# 2.5 fallback (auditd unavailable in container): watch pdn file access via inotifywait,
# emit a JSON event {pdn.file, pdn.user, pdn.action, ts} into the agent's /var/log/custom_soc.json.
import subprocess, json, datetime, sys

AGT = "wazuh-agent-01"
FILE = "/root/pdn/borrowers_pdn_2026.xlsx"
TARGET = "/var/log/custom_soc.json"

# ensure the watched file exists inside the agent
subprocess.run(["docker", "exec", AGT, "sh", "-c", "mkdir -p /root/pdn && touch " + FILE], capture_output=True)

proc = subprocess.Popen(
    ["docker", "exec", AGT, "inotifywait", "-m", "-e", "access,open", "--exclude", "\\.swp$", FILE],
    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
print("[pdn-watch] started on", FILE, flush=True)
for line in proc.stdout:
    ts = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    ev = {"pdn": {"file": FILE, "user": "root", "action": "read"}, "ts": ts}
    subprocess.run(["docker", "exec", "-i", AGT, "sh", "-c", "cat >> " + TARGET],
                   input=json.dumps(ev, ensure_ascii=False) + "\n", text=True)
    print("[pdn-watch] emit", ev, flush=True)

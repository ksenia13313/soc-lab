#!/usr/bin/env python3
# pgaudit -> /var/log/custom_soc.json (host-side shipper via docker exec bridge).
# Reads new lines from the postgres pgaudit log, parses WRITE DELETE/UPDATE AUDIT lines
# into JSON lines {db.action, db.table, db.user_role, raw, ts} and appends them into the
# agent container's /var/log/custom_soc.json (Wazuh localfile json -> manager).
# Dedup via a line-count state file (log does not rotate: log_rotation_age=0).
import subprocess, time, json, re, os, sys

PG = "soc-postgres"
AGENT = "wazuh-agent-01"
PGLOG = "/var/lib/postgresql/data/log/postgresql.log"
STATE = "/workspaces/soc-lab2/scripts/pgaudit_shipper.state"
TARGET = "/var/log/custom_soc.json"

def de(cmd, stdin=None):
    return subprocess.run(["docker", "exec"] + (["-i"] if stdin is not None else []) + [PG, "sh", "-c", cmd],
                          input=stdin, capture_output=True, text=True)

def agent_append(text):
    if not text:
        return
    subprocess.run(["docker", "exec", "-i", AGENT, "sh", "-c", "cat >> " + TARGET],
                   input=text, text=True, capture_output=True)

n = 0
if os.path.exists(STATE):
    try:
        n = int((open(STATE).read().strip() or "0"))
    except Exception:
        n = 0

AUDIT = re.compile(r"user=(?P<role>\S+) db=\S+ LOG:  AUDIT: SESSION,\d+,\d+,\w+,(?P<cmd>DELETE|UPDATE),")
TS = re.compile(r"^(?P<ts>\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d+) UTC")
TBL_DEL = re.compile(r"\bDELETE\s+FROM\s+([A-Za-z0-9_.]+)", re.I)
TBL_UPD = re.compile(r"\bUPDATE\s+([A-Za-z0-9_.]+)", re.I)

print("[shipper] started, from line", n, flush=True)
while True:
    try:
        raw = de("wc -l < " + PGLOG).stdout
        cur = int(re.sub(r"\D", "", raw) or 0)
    except Exception:
        cur = 0
    if cur > n:
        out = de("sed -n '%d,%dp' %s" % (n + 1, cur, PGLOG)).stdout
        bufs = []
        for line in out.splitlines():
            m = AUDIT.search(line)
            if not m:
                continue
            cmd = m.group("cmd").upper()
            mm = (TBL_DEL if cmd == "DELETE" else TBL_UPD).search(line)
            tbl = mm.group(1) if mm else ""
            tm = TS.search(line)
            ts = (tm.group("ts").replace(" ", "T") + "Z") if tm else ""
            ev = {"db": {"action": cmd, "table": tbl, "user_role": m.group("role")}, "raw": line, "ts": ts}
            bufs.append(json.dumps(ev, ensure_ascii=False) + "\n")
            print("[shipper] emit", cmd, tbl, m.group("role"), flush=True)
        agent_append("".join(bufs))
        n = cur
        try:
            open(STATE, "w").write(str(n))
        except Exception:
            pass
    time.sleep(3)

#!/usr/bin/env python3
# 2a: measure detection time (TTD) for a scenario. action_time -> first matching alert timestamp.
import subprocess, time, json, sys, datetime, re

MGR = "single-node-wazuh.manager-1"
LOG = "/workspaces/soc-lab2/results/detection_log.json"

def sh(c):
    return subprocess.run(["docker", "exec", MGR, "sh", "-c", c], capture_output=True, text=True).stdout

def count(rid):
    return int(re.sub(r"\D", "", sh('grep -c "\\"id\\":\\"%s\\"" /var/ossec/logs/alerts/alerts.json' % rid) or "0") or 0)

def last_alert(rid):
    return sh('grep "\\"id\\":\\"%s\\"" /var/ossec/logs/alerts/alerts.json | tail -1' % rid).strip()

scen = sys.argv[1]
if scen == "2.1":
    rids = ["106001"]
    def action():
        # suricata is flaky in the container after agent restart: ensure up, wait for rules, then curl
        subprocess.run(["docker", "exec", "wazuh-agent-01", "sh", "-c",
                        "pgrep -x suricata >/dev/null || (rm -f /var/run/suricata.pid; nohup /usr/bin/suricata -c /etc/suricata/suricata.yaml -i eth0 -D >/dev/null 2>&1; sleep 75)"],
                       capture_output=True)
        for _ in range(3):
            subprocess.run(["docker", "exec", "wazuh-agent-01", "sh", "-c",
                            "curl -s -m 8 -o /dev/null http://185.220.101.45/"], capture_output=True)
elif scen == "2.2":
    rids = ["106002"]
    def action():
        subprocess.run(["docker", "exec", "-d", "wazuh-agent-01", "/root/ransomtest/ransom_sim.sh"], capture_output=True)
elif scen == "2.3":
    rids = ["106005"]
    def action():
        subprocess.Popen(["hydra", "-l", "testsoc", "-P", "/tmp/pwlist.txt", "-t", "1", "ssh://172.18.0.6"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
elif scen == "2.4":
    rids = ["106007", "106008"]
    def action(): subprocess.run(["bash", "/workspaces/soc-lab2/scripts/verify_2_4.sh"], capture_output=True)
elif scen == "2.5":
    rids = ["106009"]
    def action(): subprocess.run(["docker", "exec", "wazuh-agent-01", "sh", "-c",
                                  "cat /root/pdn/borrowers_pdn_2026.xlsx > /dev/null"], capture_output=True)
else:
    sys.exit("unknown scenario")

base = {r: count(r) for r in rids}
at = time.time()
action()
detect_iso = None
for _ in range(60):
    time.sleep(5)
    for r in rids:
        if count(r) > base[r]:
            line = last_alert(r)
            m = re.search(r'"timestamp":"([^"]+)"', line)
            if m:
                detect_iso = m.group(1)
                break
    if detect_iso:
        break
ttd = None
if detect_iso:
    dt = datetime.datetime.strptime(detect_iso[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=datetime.timezone.utc).timestamp()
    ttd = round(dt - at, 2)
rec = {"scenario": scen,
       "action_time": datetime.datetime.fromtimestamp(at, datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
       "detect_time": detect_iso or "", "ttd_sec": ttd}
open(LOG, "a").write(json.dumps(rec) + "\n")
print(rec, flush=True)

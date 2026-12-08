#!/bin/bash
# 2a extra: 3 runs each for 2.1, 2.2, 2.3 (append to detection_log.json).
# ensure prereqs
docker exec -d wazuh-agent-01 /usr/bin/suricata -c /etc/suricata/suricata.yaml -i eth0 -D
docker exec wazuh-agent-01 bash -c 'pgrep -x rsyslogd >/dev/null || (rm -f /run/rsyslogd.pid; /usr/sbin/rsyslogd); pgrep -x sshd >/dev/null || (mkdir -p /run/sshd; /usr/sbin/sshd)'
sleep 6
for i in 1 2 3; do echo "--- 2.1 run $i ---"; python3 /workspaces/soc-lab2/scripts/detection_timer.py 2.1; sleep 30; done
for i in 1 2 3; do echo "--- 2.2 run $i ---"; python3 /workspaces/soc-lab2/scripts/detection_timer.py 2.2; sleep 30; done
for i in 1 2 3; do echo "--- 2.3 run $i ---"; python3 /workspaces/soc-lab2/scripts/detection_timer.py 2.3; sleep 30; done
echo EXT_DONE

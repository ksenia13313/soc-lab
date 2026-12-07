#!/bin/bash
# 2a runner: ensure watchers up, then 5 runs of 2.4 and 5 of 2.5 (30s pause between).
pgrep -f pgaudit_shipper >/dev/null || nohup python3 /workspaces/soc-lab2/scripts/pgaudit_shipper.sh > /workspaces/soc-lab2/results/pgaudit_shipper.log 2>&1 &
pgrep -f pdn_watcher >/dev/null || nohup python3 /workspaces/soc-lab2/scripts/pdn_watcher.sh > /workspaces/soc-lab2/results/pdn_watcher.log 2>&1 &
sleep 5
: > /workspaces/soc-lab2/results/detection_log.json
for i in 1 2 3 4 5; do echo "--- 2.4 run $i ---"; python3 /workspaces/soc-lab2/scripts/detection_timer.py 2.4; sleep 30; done
for i in 1 2 3 4 5; do echo "--- 2.5 run $i ---"; python3 /workspaces/soc-lab2/scripts/detection_timer.py 2.5; sleep 30; done
echo RUNS_DONE

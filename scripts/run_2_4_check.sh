#!/bin/bash
# 2.4 end-to-end: start shipper, run verify (DELETE/UPDATE), check delivery + alert counters.
pkill -f pgaudit_shipper 2>/dev/null; sleep 1
nohup python3 /workspaces/soc-lab2/scripts/pgaudit_shipper.sh > /workspaces/soc-lab2/results/pgaudit_shipper.log 2>&1 &
sleep 6
echo "SHIPPER_LOG:"; tail -3 /workspaces/soc-lab2/results/pgaudit_shipper.log
echo "VERIFY:"; bash /workspaces/soc-lab2/scripts/verify_2_4.sh
sleep 20
echo "SHIPPER_LOG2:"; tail -6 /workspaces/soc-lab2/results/pgaudit_shipper.log
echo "AGENT_FILE:"; docker exec wazuh-agent-01 sh -c 'tail -3 /var/log/custom_soc.json'
echo "COUNTERS:"; docker exec single-node-wazuh.manager-1 sh -c 'grep -c "\"id\":\"105001\"" /var/ossec/logs/alerts/alerts.json; grep -c "\"id\":\"105002\"" /var/ossec/logs/alerts/alerts.json'

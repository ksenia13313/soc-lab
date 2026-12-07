#!/bin/bash
# 2.5 end-to-end: add rule 103001, restart manager, start pdn watcher, trigger access, check counter.
MGR=single-node-wazuh.manager-1
TS=$(date -u +%Y%m%dT%H%M%SZ)
docker cp $MGR:/var/ossec/etc/rules/local_rules.xml /workspaces/soc-lab2/results/backups/wazuh_manager_local_rules.${TS}.bak
cat > /tmp/pdnrule.txt << 'RB'

<group name="custom_soc,pdn_access,">
  <rule id="103001" level="10">
    <decoded_as>json</decoded_as>
    <field name="pdn.file">borrowers_pdn_2026\.xlsx</field>
    <description>SOC: Access to personal-data file $(pdn.file) by $(pdn.user) outside working hours (KSB-IB-03)</description>
    <time>18:00-09:00</time>
    <group>custom_soc,pdn_access,</group>
  </rule>
</group>
RB
docker cp /tmp/pdnrule.txt $MGR:/tmp/pdnrule.txt
docker exec $MGR sh -c 'cat /tmp/pdnrule.txt >> /var/ossec/etc/rules/local_rules.xml'
echo "RULE_ADDED:"; docker exec $MGR grep -c 103001 /var/ossec/etc/rules/local_rules.xml
docker exec $MGR /var/ossec/bin/wazuh-control restart >/dev/null 2>&1; echo RESTART_DONE
sleep 15
pkill -f pdn_watcher 2>/dev/null; sleep 1
nohup python3 /workspaces/soc-lab2/scripts/pdn_watcher.sh > /workspaces/soc-lab2/results/pdn_watcher.log 2>&1 &
sleep 6
echo "WATCHER:"; tail -2 /workspaces/soc-lab2/results/pdn_watcher.log
docker exec wazuh-agent-01 sh -c 'cat /root/pdn/borrowers_pdn_2026.xlsx > /dev/null; echo READ_OK'
sleep 15
echo "COUNTERS_103001:"; docker exec $MGR sh -c 'grep -c 103001 /var/ossec/logs/alerts/alerts.json'
echo "LAST103001:"; docker exec $MGR sh -c 'grep 103001 /var/ossec/logs/alerts/alerts.json | tail -1' | cut -c1-450
echo "WATCHER2:"; tail -3 /workspaces/soc-lab2/results/pdn_watcher.log

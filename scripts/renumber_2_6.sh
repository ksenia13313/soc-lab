#!/bin/bash
# 2.6 renumber custom lab rules to 106001+ (manager local_rules.xml), restart, verify.
MGR=single-node-wazuh.manager-1
TS=$(date -u +%Y%m%dT%H%M%SZ)
docker cp $MGR:/var/ossec/etc/rules/local_rules.xml /workspaces/soc-lab2/results/backups/local_rules.xml.bak_2.6_${TS}
docker exec $MGR bash -c '
f=/var/ossec/etc/rules/local_rules.xml
sed -i \
 -e "s/id=\"102003\"/id=\"106001\"/" \
 -e "s/id=\"104003\"/id=\"106002\"/" \
 -e "s/id=\"104006\"/id=\"106003\"/" \
 -e "s/id=\"104007\"/id=\"106004\"/" \
 -e "s/id=\"100854\"/id=\"106005\"/" \
 -e "s/id=\"100855\"/id=\"106006\"/" \
 -e "s/id=\"105001\"/id=\"106007\"/" \
 -e "s/id=\"105002\"/id=\"106008\"/" \
 -e "s/id=\"103001\"/id=\"106009\"/" \
 $f
echo "OLD_IDS_LEFT:"; grep -cE "id=\"(102003|104003|104006|104007|100854|100855|105001|105002|103001)\"" $f
echo "NEW_IDS:"; grep -oE "id=\"10600[0-9]\"" $f | sort
'
docker exec $MGR /var/ossec/bin/wazuh-control restart >/dev/null 2>&1; echo RESTART_DONE
sleep 15
docker exec $MGR /var/ossec/bin/wazuh-control status 2>&1 | grep -i analysisd
echo "ALL_CUSTOM_RULES:"; docker exec $MGR grep -oE "id=\"10600[0-9]\"" /var/ossec/etc/rules/local_rules.xml | sort | tr "\n" " "; echo

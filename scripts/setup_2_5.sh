#!/bin/bash
# 2.5 setup: create pdn dir + borrowers_pdn_2026.xlsx in agent, install auditd/inotify-tools, try audit rule.
AGT=wazuh-agent-01
# 1) generate the pdn file on the host (openpyxl if present, else minimal)
python3 - <<'PY' 2>/dev/null || echo "placeholder pdn" > /tmp/borrowers_pdn_2026.xlsx
import openpyxl
wb=openpyxl.Workbook(); ws=wb.active
ws.append(["id","fio","phone"])
for i in range(1,4):
    ws.append([i,"Client %d"%i,"7999000000%d"%i])
wb.save("/tmp/borrowers_pdn_2026.xlsx")
print("openpyxl_xlsx_ok")
PY
ls -la /tmp/borrowers_pdn_2026.xlsx
# 2) put it in the agent, install tools, try auditd
docker exec $AGT mkdir -p /root/pdn
docker cp /tmp/borrowers_pdn_2026.xlsx $AGT:/root/pdn/borrowers_pdn_2026.xlsx
docker exec $AGT bash -c '
apt-get update -qq >/tmp/apt25.log 2>&1
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq auditd inotify-tools >>/tmp/apt25.log 2>&1
echo INSTALL_RC=$?
ls -la /root/pdn/
echo "=== auditd ==="; pgrep -x auditd >/dev/null || /sbin/auditd 2>&1; echo AUDITD_RC=$?; sleep 1; pgrep -x auditd || echo NO_AUDITD
echo "=== auditctl ==="; auditctl -w /root/pdn/borrowers_pdn_2026.xlsx -p r -k pdn_access 2>&1; echo AUDITCTL_RC=$?; auditctl -l 2>&1 | tail -2
echo "=== inotifywait ==="; command -v inotifywait || echo NO_INOTIFY
'

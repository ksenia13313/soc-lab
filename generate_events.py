#!/usr/bin/env python3
"""Генерирует /tmp/custom_soc.json со свежими метками времени.
События всегда попадают в окно Last 24 hours дашборда."""
import json, datetime

now = datetime.datetime.now(datetime.timezone.utc)

def ts(delta_min):
    return (now - datetime.timedelta(minutes=delta_min)).strftime("%Y-%m-%dT%H:%M:%S.000Z")

lines = []
# Сценарий 1: 7 событий 4625 с шагом 5 секунд (брутфорс i.ivanov)
t0 = now - datetime.timedelta(minutes=30)
for i in range(7):
    t = (t0 + datetime.timedelta(seconds=5 * i)).strftime("%Y-%m-%dT%H:%M:%S.000Z")
    lines.append({
        "win": {"system": {"eventID": "4625", "timestamp": t},
                "eventdata": {"targetUserName": "i.ivanov", "ipAddress": "192.168.164.210"}}})
# Сценарий 2: аномальный исходящий трафик ~4.8 ГБ
lines.append({"source": {"ip": "192.168.164.146", "port": 51842},
              "destination": {"ip": "185.220.101.45", "port": 443},
              "network": {"bytes": 5175435264},
              "timestamp": ts(25)})
# Сценарий 3: доступ к ПДн (4663)
lines.append({"win": {"system": {"eventID": "4663", "timestamp": ts(20)},
                      "eventdata": {"subjectUserName": "m.petrova",
                                    "objectName": "D:\\Shares\\Finance\\borrowers_pdn_2026.xlsx"}},
              "timestamp": ts(20)})
# Сценарий 4: шифровальщик (KSC)
lines.append({"agent": {"ip": "192.168.164.146"},
              "ksc": {"event_type": "GNRL_EV_VIRUS_FOUND",
                      "malware_family": "Trojan-Ransom.Win32.LockBit",
                      "file_path": "C:\\Users\\user\\Downloads\\invoice_scan.exe"},
              "timestamp": ts(15)})
# Сценарий 5: привилегированный пользователь в СУБД
lines.append({"db": {"user": "sec_admin", "user_role": "admin", "action": "DELETE",
                     "table": "loan_contracts", "record_id": "LN-2026-08492"},
              "timestamp": ts(10)})

with open("/tmp/custom_soc.json", "w") as f:
    for l in lines:
        f.write(json.dumps(l, ensure_ascii=False) + "\n")
print(f"[+] Записано {len(lines)} событий в /tmp/custom_soc.json (timestamp от {ts(30)})")

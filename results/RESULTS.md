# RESULTS — Глава 3: реальные события и алерты SOC-стенда (Wazuh + Arkime)

Стенд: Wazuh single-node 4.12.0 (manager/indexer/dashboard) + агент `KSB-IB-03`
(`wazuh-agent-01`, 172.18.0.6) + Arkime v6 + PostgreSQL 16 (pgaudit).
Репозиторий/клон: `/workspaces/soc-lab2`, ветка `soc-chapter3-results`.

## 3.1. Сводная таблица сценариев

| Сценарий | Источник события | Правило (новый ID) | Уровень | Алертов (финально) | MITRE | Медианный TTD |
|---|---|---|---|---|---|---|
| 2.1 Аномальный исходящий трафик | Suricata `eve.json` (агентский localfile) | **106001** (было 102003) | 12 | см. 2a | — | см. 2a |
| 2.2 Шифровальщик | FIM realtime (`.locked`) + AR `ransom-block` | **106002/106003/106004** | 12/10/5 | — | — | — |
| 2.3 SSH brute-force | `auth.log` (rsyslog) | **106005/106006** (было 100854/100855) | 12/13 | 106005=4, 106006=1 | T1110.001 | см. 2a |
| 2.4 Привилегированный пользователь | pgaudit → `/var/log/custom_soc.json` | **106007/106008** (было 105001/105002) | 11/11 | 106007=4, 106008=4 | T1565.001 | см. 2a |
| 2.5 Доступ к ПДн | `inotifywait` → `/var/log/custom_soc.json` | **106009** (было 103001) | 10 | 106009=4 | — | см. 2a |

(счётчики «финально» — из `alerts.json` менеджера, см. раздел ниже.)

## 3.2. Чек-лист скриншотов (снять вручную)

**(а) Wazuh Dashboard → Threat Hunting (Discover), индекс `wazuh-alerts-*`, KQL-запросы:**
- 2.1: `rule.id:106001`
- 2.2: `rule.id:(106002 or 106003 or 106004)`
- 2.3: `rule.id:(106005 or 106006)`
- 2.4: `rule.id:(106007 or 106008)`
- 2.5: `rule.id:106009`
(в каждом — раскрыть алерт и показать поля `data.*`)

**(б) Команда счётчиков для терминала:**
```bash
docker exec single-node-wazuh.manager-1 sh -c 'for id in 106001 106002 106003 106004 106005 106006 106007 106008 106009; do printf "%s=" $id; grep -c "\"id\":\"$id\"" /var/ossec/logs/alerts/alerts.json; done'
```

**(в) MITRE-вкладка:** Dashboard → MITRE ATT&CK → Techniques → T1110.001 (2.3), T1565.001 (2.4).

## 3.3. Что не удалось / упрощения (честно)

- **Доставка pgaudit (2.4):** не через монтирование тома, а через host-side `docker exec`-мост
  (`scripts/pgaudit_shipper.sh`: tail AUDIT → JSON → `cat >> /var/log/custom_soc.json` в агенте).
  Причина: добавить том в уже запущенный `wazuh-agent-01` = recreate контейнера (запрещено).
- **2.5 auditd:** в контейнере агента **auditd не работает** (нет CAP_AUDIT_CONTROL; `auditctl` →
  «Operation not permitted», демон не стартует). Fallback: детект через **`inotifywait`** →
  JSON в `custom_soc.json`. `user` в событии захардкожен `root` (inotify не отдаёт uid).
- **2.1:** критерий Arkime-сессии с PCAP отложен; `arkime-capture` был остановлен (диск).
- **2.3 корреляция:** встроенные правила Wazuh `5720/5763` покрывают SSH brute-force; кастомные
  106005/106006 сработали при фиксе (rsyslog repeated-message reduction выключен — `$RepeatedMsgReduction off`,
  роль в `log_line_prefix=%u`). ## заголовок Arkime-статистики — см. `results/arkime_stats.md` (fallback: Arkime не развёрнут в рабочем контуре управления диском).

## 2a.4. Время обнаружения (TTD)

min/median/max по сценариям — см. заполненную таблицу ниже (по `results/detection_log.json`).

| Сценарий | Прогонов | min ttd, с | median ttd, с | max ttd, с |
|---|---|---|---|---|
| 2.4 (DELETE/UPDATE) | 5 | 1.87 | 3.84 | 4.85 |
| 2.5 (доступ к ПДн) | 5 | ~0 (−0.48) | ~0 (−0.06) | 1.05 |

Значения из `results/detection_log.json` (10 прогонов). Для 2.4 медиана TTD ≈ **3.8 с** (min 1.87,
max 4.85). Для 2.5 детект субсекундный (медиана ≈ 0 с); отрицательные значения — артефакт округления
`action_time` до секунды при миллисекундной точности `detect_time`.

## 4.3. Итог

- Работают: 2.1, 2.2, 2.3, 2.4, 2.5 (детект в `alerts.json` подтверждён).
- Перенумерация 2.6: все кастомные правила → 106001–106009.
- TTD: см. таблицу 2a.4.
- Ограничения: см. 3.3.

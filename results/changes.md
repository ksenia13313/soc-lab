# changes.md — Что изменено на стенде

Клон: /workspaces/soc-lab2, ветка `soc-chapter3-results`.
Формат: дата (UTC) — что — зачем — как откатить.
## 2.6. Таблица перенумерации кастомных правил (диапазон 106001+)

| Старый ID | Новый ID | Файл (менеджер) | Описание |
|---|---|---|---|
| 102003 | **106001** | `/var/ossec/etc/rules/local_rules.xml` | Tor-exit 185.220.101.45 (Suricata) |
| 104003 | **106002** | там же | Ransomware `.locked` (FIM realtime) |
| 104006 | **106003** | там же | AR ransom-block: host blocked |
| 104007 | **106004** | там же | AR ransom-block: host unblocked |
| 100854 | **106005** | там же | SSH brute-force (>5/60s, user) |
| 100855 | **106006** | там же | SSH brute-force (>20/300s, src_ip) |
| 105001 | **106007** | там же | Привилег. пользователь: DELETE loan_contracts (pgaudit) |
| 105002 | **106008** | там же | Привилег. пользователь: UPDATE loan_contracts (pgaudit) |
| 103001 | **106009** | там же | Доступ к ПДн borrowers_pdn_2026.xlsx вне 09:00–18:00 |

Заменены только `id="..."`; ссылки на встроенные правила (554/5760/86601) не менялись. Бэкап: `results/backups/local_rules.xml.bak_2.6_<TS>`. Скрипт: `scripts/renumber_2_6.sh`.



## 2026-12-07
### Диск и Vulnerability Detector (Шаг 1.3, КОНТРОЛЬНАЯ ТОЧКА)
- Причина забивания диска на 100%: модуль **Vulnerability Detector** скачивал фиды (CMS) в `/var/ossec/queue/vd_updater` → разрослись до ~11 ГБ.
- Фактическую правку работающего менеджера выполняет ПОЛЬЗОВАТЕЛЬ: в томе `single-node_wazuh_etc` файл `/var/ossec/etc/ossec.conf` получил `<vulnerability-detection><enabled>no</enabled>` + `<index-status>no</index-status>`; очередь `vd_updater`/`vd` очищена (1 МБ); диск → 7.7 ГБ свободно (75%).
- **Ключевой нюанс (почему правка «не сработала» сразу):** хостовый `wazuh-docker/single-node/config/wazuh_cluster/wazuh_manager.conf` монтируется в контейнер как `/wazuh-config-mount/etc/ossec.conf`, а init-скрипт `cp -r $WAZUH_CONFIG_MOUNT/* /var/ossec` пишет `ossec.conf` только если его нет. Так как `/var/ossec/etc/ossec.conf` уже существует в томе `wazuh_etc`, хостовый файл НЕ применяется к работающему менеджеру. Поэтому правки только через хостовый файл недостаточны.
- Откат: восстановить VD (`enabled yes`) в `/var/ossec/etc/ossec.conf` + перезапуск модулей менеджера (по согласованию с пользователем).
- Создан `results/scripts/disk_maintenance.sh` (`chmod +x`) — периодическая чистка диска по правилам (порог 2 ГБ; защита от раздувания очереди VD >1000 МБ со стопом/очисткой/стартом менеджера). Запрещённые операции не выполняются.
- Подтверждено пользователем: отключение `vulnerability-detection`, `sca`, `indexer`, `synchronization` — ОЖИДАЕМО (доставка алертов идёт через filebeat, `<indexer>` на неё не влияет).

### Восстановление `<rule_test>` (Шаг 1.3, по указанию пользователя)
- Зачем: `wazuh-logtest` нужен для проверки кастомных правил главы 2; его отключение не планировалось.
- Бэкап работающего конфига: `results/backups/ossec.conf.volume.20261207T174753Z.bak` (8565 Б; снят через `docker cp single-node-wazuh.manager-1:/var/ossec/etc/ossec.conf …`).
- Правка в том-конфиге `/var/ossec/etc/ossec.conf`: `sed -i '/<rule_test>/,/<\/rule_test>/ s|<enabled>no</enabled>|<enabled>yes</enabled>|'`.
- Применение: `docker exec single-node-wazuh.manager-1 /var/ossec/bin/wazuh-control restart` → все демоны `running`; `agent_control -l` → KSB-IB-03 Active; `<vulnerability-detection>` остался `enabled no` + `index-status no`.
- Больше конфиг НЕ менялся. Откат: вернуть `<enabled>no</enabled>` или восстановить из бэкапа + restart (по согласованию).

### Шаг 2.1 — Suricata на агенте KSB-IB-03 (`wazuh-agent-01`)
- `apt-get install suricata` → **Suricata 6.0.4**; `python3-pip`; `suricata-update` 1.2.3 (`/usr/bin/suricata-update`).
- `suricata-update update-sources`; `suricata-update enable-source et/open` (→ `/var/lib/suricata/update/sources/et-open.yaml`); `suricata-update` → `/var/lib/suricata/rules/suricata.rules` (**69542 loaded, 53565 enabled**, включает `emerging-tor`; `grep 185.220.101.45` — sid 2520030+).
- **Fix `/etc/suricata/suricata.yaml`**: `default-rule-path: /etc/suricata/rules` → `/var/lib/suricata/rules` (иначе «No rule files match» → 0 правил). Откат: вернуть `/etc/suricata/rules`.
- Запуск: `suricata -c /etc/suricata/suricata.yaml -i eth0 -D` (нужен только CAP_NET_RAW — присутствует; CAP_NET_ADMIN нет, промису не ставит, но своего трафика достаточно).
- **Агентский `ossec.conf`** (том `single-node_wazuh-agent-etc`): бэкап → `results/backups/wazuh_agent_ossec.conf.20261207T180522Z.bak` (5374 Б); добавлен блок `<localfile><log_format>json</log_format><location>/var/log/suricata/eve.json</location></localfile>`; рестарт агента (`wazuh-control start`).
- **Побочные исправления (обязательные):** (а) конфа содержала **два корневых `<ossec_config>`** → невалидный XML (`junk after document element: line 181`) → корни объединены в один; (б) после `docker cp` файл стал `660 UNKNOWN:UNKNOWN` → `chown root:wazuh` + `chmod 660` (иначе agentd: «Error reading XML file … Permission denied»).

### 🚨 Диск-авария и `arkime-capture` (2026-12-07T18:31Z)
- Причина: `arkime-capture` с `network_mode: host` пишет ВЕСЬ трафик хоста в один PCAP (`single-node_arkime_pcap/...00000105.pcap.zst` = 7.2 ГБ, рост ~110 МБ/мин).
- Диск дошёл до 100% (~64–119 МБ свободно). Действие: `docker stop arkime-capture` (рост остановлен; НЕ truncate/prune). Индексер жив.
- Выполнено (по решению пользователя): удалён старый `...00000103.pcap.zst` (2.8 ГБ); оставлены `...00000105` (7.5 ГБ, свежий) и `...00000101` (188 МБ). `df` = **2.9 ГБ свободно (91%)**.

### Правило 102003 переведено на Suricata-поля (Шаг 2.1)
- Причина: eve.json отдаёт `src_ip`/`dest_ip`/`alert.*`, а прежнее `102003` было под Arkime-JSON (`source.ip`/`network.bytes`/`destination.ip`, `if_sid` 101000→102001→102002) → не срабатывало (rule.id 102003 = 0).
- Файл: `/var/ossec/etc/rules/local_rules.xml` в томе `single-node_wazuh_etc`. Бэкап → `results/backups/wazuh_manager_local_rules.20261207T184935Z.bak` (497 Б).
- Добавлено (имя поля `dest_ip` — из живого алерта 86601, `data.dest_ip`):
  ```
  <group name="custom_soc,suricata,tor,">
    <rule id="102003" level="12" overwrite="yes">
      <if_sid>86601,102002</if_sid>
      <field name="dest_ip">185\.220\.101\.45</field>
      <description>Разведочный запрос на Tor-выходной узел 185.220.101.45 (Suricata: KSB-IB-03)</description>
    </rule>
  </group>
  ```
- Применение: `docker exec single-node-wazuh.manager-1 /var/ossec/bin/wazuh-control restart` → в `/var/ossec/logs/ossec.log` только WARNINGS (7613: `overwrite` на несуществующий id — грузится; 7617: `if_sid 102002` не найден → игнор, `86601` сохранён).
- Результат: `curl http://185.220.101.45` с агента → `rule.id:102003` = **4** в `alerts.json` (level 12) и **4** в индексёре. Arkime-ветка (`102001/102002`) не тронута.
- Откат: восстановить бэкап `local_rules.xml` + restart менеджера.

### Шаг 2.2 — Шифровальщик (симулятор + FIM realtime + rule 104003 + AR)
- **Симулятор:** `/root/ransomtest/ransom_sim.sh` на агенте — создаёт `victim_<ts>_N.docx.locked` (и plaintext-«жертвы»), затем висит (`while true sleep 3600`), чтобы AR мог его `pkill`.
- **FIM realtime:** в агентский `ossec.conf` (`<syscheck>`) добавлен `<directories realtime="yes">/root/ransomtest</directories>`; бэкап → `results/backups/wazuh_agent_ossec.conf.20261207T191944Z.bak`; агент перезапущен.
- **Правило `104003`** (manager `local_rules.xml`): `<if_sid>554</if_sid>` + `<field name="file">\.locked$</field>`, level 12. Рабочее поле **`file`** подтверждено тест-матрицей (`file`=3 / `syscheck.path`=0 / no-field=0); диагностические `104004`/`104005` удалены, остался один `104003`.
- **Active Response `ransom-block`:** скрипт `/var/ossec/active-response/bin/ransom-block` (root:wazuh, 750) на агенте + в manager `ossec.conf` блоки `<command>ransom-block</command>` и `<active-response>` (`location local`, `rules_id 104003`, `timeout 900`). Действия: `185.220.101.45` → `/etc/hosts.deny` + маркер `/var/ossec/etc/ransom-block.marker`, `pkill -9 -f ransom_sim.sh`, запись в `active-responses.log`; ветка `delete` снимает блок.
- **Почему не iptables:** в контейнере агента нет бинарника `iptables` и нет CAP_NET_ADMIN → блокировка через `hosts.deny`.
- ⚠️ Таймаут в лабе укорочен до **60 с** для верификации `delete`; финально — **900 с**.
- **Проверено вживую:** симулятор → FIM → `104003` → AR автоматически (`hosts.deny`=`ALL: 185.220.101.45`, маркер, pkill, лог); `delete` (вручную) → `no-deny`/`no-marker`.
- Откат: восстановить бэкапы обоих конфигов + restart; удалить `/root/ransomtest` и `/var/ossec/active-response/bin/ransom-block`.

### AR-события в alerts.json (Task «свежие алерты для скринов»)
- Проблема: агент мониторит `/var/ossec/logs/active-responses.log`, но встроенные AR-правила Wazuh (`ar_log` id 600-607, `ar_log_json` id 650+) требуют формат `…/active-response/bin/<script> <type> …` (или `…active-response/bin/<script>: {json}`) и **не матчат** наши строки `ransom-block: add/delete …` → AR-алертов было 0.
- Решение: в manager `local_rules.xml` добавлены правила:
  ```xml
  <group name="custom_soc,active_response,">
    <rule id="104006" level="10"><match>ransom-block: add</match>
      <description>SOC: Active Response ransom-block - host blocked (185.220.101.45)</description>
      <group>custom_soc,active_response,ransom_block,</group></rule>
    <rule id="104007" level="5"><match>ransom-block: delete</match>
      <description>SOC: Active Response ransom-block - host unblocked (185.220.101.45)</description>
      <group>custom_soc,active_response,ransom_block,</group></rule>
  </group>
  ```
  Бэкап → `results/backups/wazuh_manager_local_rules.*.bak`. `wazuh-control restart`.
- Результат: `104006`=12, `104007`=2 в `alerts.json` (`location=/var/ossec/logs/active-responses.log`). Опционально можно переписать AR-скрипт в формат `ar_log` и удалить правила — не требуется.
- Откат: удалить группу `custom_soc,active_response` + restart.

### Бэкапы (Шаг 1.3)
- Создан каталог `results/backups/`, сняты датированные копии (TS `20261207T170341Z`):
  - `wazuh.yml.root.20261207T170341Z.bak` — root `config/wazuh_dashboard/wazuh.yml`
  - `docker-compose.root.20261207T170341Z.bak` — корневой `docker-compose.yml`
  - `docker-compose.single-node.20261207T170341Z.bak` — `wazuh-docker/single-node/docker-compose.yml`
  - `wazuh.yml.single-node.gitHEAD.20261207T170341Z.bak` — git-версия single-node `wazuh.yml`
- Откат: скопировать нужный `.bak` обратно.

### Исправление конфига дашборда (ошибка «duplicated mapping key: hosts:»)
- Убран дублирующий ключ `hosts:` в root `config/wazuh_dashboard/wazuh.yml` — оставлен один блок (ID `1513629884013`, `wazuh-wui`).
- `wazuh-docker/single-node/config/wazuh_dashboard/wazuh.yml`: путь был **каталогом-заглушкой** (Docker создал его после удаления файла). Каталог удалён (`rmdir`/`sudo rmdir`), создан обычный файл с одним блоком `hosts:`.
- Зачем: без этого `single-node-wazuh.dashboard-1` не стартовал.
- Откат: восстановить из бэкапов выше.

### Запуск дашборда
- `docker start single-node-wazuh.dashboard-1` (без пересоздания). Результат: `Up`, `0.0.0.0:443->5601`, в логах `Server running at https://0.0.0.0:5601`; `curl -sk https://localhost` → HTTP 302 (редирект на страницу входа).

### Зафиксированные решения
- **Образы Wazuh оставлены 4.12.0** (НЕ обновляем до 4.14.x) — по указанию пользователя.
- Портовые пробросы **не меняю** (single-node: 1514,1515,55000,9200 tcp; 514/udp; dashboard 443:5601; 2514 не проброшен).

### НЕ трогал на этом шаге (по указанию)
- `ossec.conf` (wazuh_manager.conf) — правки менеджера отдельно, после согласования.
- Arkime и агент НЕ поднимал; compose не менял; контейнеры не пересоздавал.

## Открытые вопросы (требуют решения пользователя)
- Пароль Wazuh API у running single-node manager = `MyS3cr37P450r.*-` (env), а документированный = `MyS3cr3tP4ssw0rd*` → плагин Wazuh в дашборде отдаёт 401, пока в `wazuh.yml` стоит документированный пароль. Варианты: (a) в single-node `wazuh.yml` поставить фактический `MyS3cr37P450r.*-`; (b) сменить пароль API менеджера на `MyS3cr3tP4ssw0rd*` (смена конфига менеджера — требует согласования).

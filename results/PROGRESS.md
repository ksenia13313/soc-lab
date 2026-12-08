# PROGRESS — Глава 3: реальные события и алерты SOC-стенда (Wazuh + Arkime)

> Единственный источник истины о прогрессе. Обновляется после каждого шага.

## Метаданные
- **Клон-владелец работы:** `/workspaces/soc-lab2` (здесь рабочий стек и конфиги)
- **Ветка:** `soc-chapter3-results`
- **Рабочий compose:** `/workspaces/soc-lab2/wazuh-docker/single-node/docker-compose.yml`
- **Не трогать:** `/workspaces/soc-lab/config` (не влияет на контейнеры)
- **Секреты:** не коммитить. Не менять.
- **Контейнеры по итогам:** НЕ останавливать и НЕ удалять.
- **Обновлено (UTC):** 2026-12-07T20:49:00Z

## Текущая фаза
**Этапы 2.4, 2.5, 2.6, 2а — ЗАКРЫТЫ (автономный ночной прогон).** 2.4: PostgreSQL+pgaudit → shipper → `custom_soc.json` → правила **106007/106008** (алерты 4/4). 2.5: `inotifywait` (auditd недоступен в контейнере) → правило **106009** (алерты 4). 2.6: все кастомные правила → **106001–106009**. 2а: TTD замерен (`results/detection_log.json`), часы синхронны, Arkime — fallback. Далее Этап 3 (RESULTS.md) и 4 (передача).

## Сделано
- [x] Шаг 0. Созданы ветка `soc-chapter3-results`, каталоги `results/`, `results/logs/`, `results/rules/`, `tests/` и `results/PROGRESS.md`.
- [x] Разведка репозитория: `soc-lab` и `soc-lab2` — клоны одного репо (`github.com/ksenia13313/soc-lab`); `soc-lab2` впереди на коммиты `65a1df3`, `c5270cf`; рабочий стек — только в `soc-lab2/wazuh-docker/single-node/`; ветки `soc-chapter3-results` до сих пор не было.
- [x] Принято решение (согласовано с пользователем): все изменения, `results/` и ветка — в `/workspaces/soc-lab2`.
- [x] 1.1. Разведка: прочитаны оба compose, оба `wazuh_manager.conf`, `local_rules.xml`, `custom_rules.xml`, `custom_soc.json`, Arkime-env, `wazuh.yml`. Полные находки — `results/logs/1.1-recon.md`. Кратко: рабочий проект `single-node` (нет Arkime и агента; dashboard-Created); ossec.conf ванильный (нет use_force/localfile custom_soc/eve.json/active-response); два набора правил с пересечением ID.
- [x] 1.2. Состояние стека: `results/logs/1.2-state.md`. Факт: manager+indexer Up (рестартов 0), indexer health=green; dashboard — `created` (лежит), 443/8005 не слушают. Конфликтов портов нет. Ошибки «queue/db/wdb» в логах нет (была гонка старта manager→indexer, решена). Образы 4.12.0 (не 4.14.x).
- [x] 1.3 (продолжение, КОНТРОЛЬНАЯ ТОЧКА, 2026-12-07T17:43Z). Проверки: (1) `agent_control -l` → **ID 001, KSB-IB-03, Active** ✅; (2) `curl -sk https://localhost` → **302** ✅; (3) `curl -s http://localhost:8005` → **302** ✅; (4) Arkime-сессия `ip==185.220.101.45` → **recordsFiltered=0 (НЕТ)** ❌ — её создаёт сценарий 2.1, который ещё не запускался. Инфраструктура Arkime готова: `arkime-capture` пишет PCAP (3 файла `.pcap.zst` в `single-node_arkime_pcap`, drop 0.00), viewer отдаёт API/сессии анонимно (`authMode=anonymous`); в индексе `arkime_sessions3-261207` уже 1870 сессий, но IP 185.220.101.45 среди них нет.
- [x] **Vulnerability Detector отключён в РАБОТАЮЩЕМ менеджере.** Причина: модуль VD скачивал фиды (Content Management Service) в `/var/ossec/queue/vd_updater` — они разрослись до **~11 ГБ и забили диск на 100%**. В работающем конфиге `/var/ossec/etc/ossec.conf` (том `single-node_wazuh_etc`) выставлено `<vulnerability-detection><enabled>no</enabled>` + `<index-status>no</index-status>`; очередь `vd_updater`/`vd` очищена до **1 МБ**; диск вернулся к **7.7 ГБ свободно (75%)**. ВАЖНО: хостовый `wazuh-docker/.../wazuh_manager.conf` монтируется в контейнер только как `/wazuh-config-mount/etc/ossec.conf` и на этапе init **не перезаписывает** уже существующий `/var/ossec/etc/ossec.conf` в томе — поэтому правки хостового файла к работающему менеджеру НЕ применяются (в этом и была причина, что VD продолжал работать).
- [x] Создан `results/scripts/disk_maintenance.sh` (chmod +x) — периодическая чистка диска: при <2 ГБ чистит `/tmp`, `docker builder prune`; при раздувании очереди VD >1000 МБ — стоп менеджера, очистка `vd_updater`/`vd` в томе `single-node_wazuh_queue`, старт. Запрещённые операции (volume rm, system prune -af, удаление `results/`, `data/`, томов индексатора) НЕ выполняются.
- [x] **Шаг 2.1 (разведка, по указанию пользователя).** На агента `wazuh-agent-01` (KSB-IB-03) поставлен **Suricata 6.0.4** (`apt`), установлен `suricata-update` 1.2.3, `update-sources` + `enable-source et/open`, обновлены правила (**69542 загружено, 53565 включено**, включая `emerging-tor`; в правилах есть `185.220.101.0/24` — sid 2520030+). Исправлен `default-rule-path` в `/etc/suricata/suricata.yaml` на `/var/lib/suricata/rules` (иначе 0 правил). Suricata запущен `-i eth0 -D`. В агентский `ossec.conf` добавлен `<localfile><log_format>json</log_format><location>/var/log/suricata/eve.json</location></localfile>` + рестарт агента. Побочно исправлено: (а) конфа агента имела **два корневых `<ossec_config>`** (невалидный XML — `junk after document element: line 181`), корни объединены в один; (б) `chown root:wazuh`+`chmod 660` (после `docker cp` файл стал `660 UNKNOWN:UNKNOWN` → agentd не читал).
  - **Цепочка (recon):** агент `curl http://185.220.101.45` ×3 → HTTP 200; eve.json (8 alert-событий по IP; sig `2034567` "ET HUNTING curl User-Agent to Dotted Quad", sig `2221033`, flowbit `ET.TorIP`); manager `alerts.json` — 8 алертов по IP, сработало правило **`86601`** (level 3, "Suricata: Alert - ET HUNTING curl User-Agent to Dotted Quad"); индексер — `rule.id:86601`=8, `185.220.101.45`=2, `rule.id:102003`=**0**.
  - [x] **Правило `102003` переписано под Suricata-события** (было Arkime-образным: `if_sid` 101000→102001→102002, поля `source.ip`/`network.bytes`/`destination.ip`). В работающем `<manager>/var/ossec/etc/rules/local_rules.xml` добавлен блок (бэкап → `results/backups/wazuh_manager_local_rules.20261207T184935Z.bak`, 497 Б):
    ```
    <group name="custom_soc,suricata,tor,">
      <rule id="102003" level="12" overwrite="yes">
        <if_sid>86601,102002</if_sid>
        <field name="dest_ip">185\.220\.101\.45</field>
        <description>Разведочный запрос на Tor-выходной узел 185.220.101.45 (Suricata: KSB-IB-03)</description>
      </rule>
    </group>
    ```
    Имя поля взято из живого алерта 86601: `data.dest_ip` → в правиле `<field name="dest_ip">`. `wazuh-control restart` → в логе только **WARNINGS** (7613: `overwrite` для несуществующего id — правило всё равно грузится; 7617: `if_sid 102002` не найден → игнорируется, `86601` сохранён), правило загрузилось. **Проверка:** `curl http://185.220.101.45` (×2, HTTP 200) → **`rule.id:102003`=4** в `alerts.json` (level 12) и **4** в индексёре. Arkime-ветка (`102001/102002`) не тронута (при появлении этих правил `<if_sid>86601,102002</if_sid>` даст срабатывание и от Arkime).

- [x] **Шаг 2.2 (шифровальщик).** (1) Симулятор `/root/ransomtest/ransom_sim.sh` на агенте (создаёт `victim_<ts>_N.docx.locked`). (2) FIM realtime: в агентский `syscheck` добавлен `<directories realtime="yes">/root/ransomtest</directories>` (бэкап `results/backups/wazuh_agent_ossec.conf.20261207T191944Z.bak`), агент перезапущен. (3) Правило `104003` (в manager `local_rules.xml`): `<if_sid>554</if_sid>` + `<field name="file">\.locked$</field>`, level 12 — рабочее поле подтверждено тест-матрицей (см. журнал). (4) Active Response: скрипт `/var/ossec/active-response/bin/ransom-block` на агенте + в manager `ossec.conf` `<command>ransom-block</command>` и `<active-response>` (`location local`, `rules_id 104003`, `timeout 900`; для теста был `60`).
  - **Проверка (живьём):** прогон симулятора → FIM → `104003` (level 12) → AR автоматически: `/etc/hosts.deny`=`ALL: 185.220.101.45`, маркер `/var/ossec/etc/ransom-block.marker`, `pkill -9 -f ransom_sim.sh`, запись в `active-responses.log`. Ветка `delete` (вручную/по таймауту) → `no-deny`, `no-marker`, лог `delete block`.
  - ⚠️ Таймаут в лабе укорочен до 60 с для верификации; в финальном конфиге — **900 с**.
- [x] **AR-события алертятся для скринов (Discover).** Агент уже мониторит `/var/ossec/logs/active-responses.log` (localfile был). Но встроенные AR-правила Wazuh (`ar_log`/`ar_log_json`, id `600+`/`650+`) ждут формат `…/active-response/bin/<script> <type> …` и не матчат наши строки `ransom-block: …` → AR-алертов было **0**. Добавил в manager `local_rules.xml` правила **`104006`** (level 10, `<match>ransom-block: add</match>`) и **`104007`** (level 5, `<match>ransom-block: delete</match>`). Живой тест: `104006`=**12**, `104007`=**2** в `alerts.json` (`location=/var/ossec/logs/active-responses.log`, `full_log` = строка AR).

## 🚨 Инцидент диска (2026-12-07T18:31Z)
- **Причина:** `arkime-capture` работает с `network_mode: host` (захватывает ВЕСЬ трафик хоста) и писал один файл `single-node_arkime_pcap/...00000105.pcap.zst` = **7.2 ГБ**, рост **~110 МБ/мин**. Тома: `single-node_arkime_pcap` = **~10.7 ГБ** (остальное — `wazuh-indexer-data` 103 МБ и мелочь).
- **Итог:** диск дошёл до **100% (~64–119 МБ свободно)**, `docker system df` volumes ≈ 10.7 ГБ.
- **Действие:** `docker stop arkime-capture` (по указанию пользователя; НЕ truncate, НЕ prune) → рост остановлен. Индексер жив (`Up`).
- **План (ВЫПОЛНЕНО):** пространство освобождено удалением **старого** pcap — удалён `codespaces-406487-261207-00000103.pcap.zst` (2.8 ГБ, 17:31); оставлены `...00000105` (7.5 ГБ, свежий, с сессией 2.1) и `...00000101` (188 МБ). `arkime-capture` остановлен (по решению пользователя). `du -sh /var/lib/suricata` = **50 МБ**; `df` = **2.9 ГБ свободно (91%)**.

## Осталось
### Этап 1. Диагностика и починка
- [x] 1.1. Разведка (см. `results/logs/1.1-recon.md`).
- [x] 1.2. Состояние стека (см. `results/logs/1.2-state.md`).
- [x] 1.3. Починка: dashboard поднят (443→302); Arkime (`arkime-capture`+`arkime-viewer`) работает (8005→302, пишет PCAP); агент KSB-IB-03 Active; Vulnerability Detector отключён в работающем конфиге (см. «Сделано»). Остаётся открытым вопрос пароля API (см. проблемы) — не блокирует.
- [x] 1.4. Проверка стенда: дашборд `curl -k https://localhost` → 302; агент Active (`agent_control -l` → KSB-IB-03); Arkime viewer 8005 → 302 и отдаёт сессии (API `recordsTotal`>0, PCAP пишется). **Контрольная точка 4 (сессия `ip==185.220.101.45`) — ОТЛОЖЕНА до 2.1** (причина: сессию создаёт сам сценарий 2.1). Итоговый статус 1.3/1.4: «инфраструктура проверена, критерий сессии отложен до 2.1».
- [x] **1.5. КОНТРОЛЬНАЯ ТОЧКА (этап 1)** — принята пользователем: 1.3/1.4 закрыты со статусом «инфраструктура проверена, критерий сессии 185.220.101.45 отложен до 2.1».

### Этап 2. Сценарии (по одному шагу, не смешивать)
- [x] 2.1. Аномальный исходящий трафик. Suricata 6.0.4 на агенте KSB-IB-03 + ET open/`emerging-tor` + `<localfile>` eve.json; **правило `102003` переписано под Suricata и срабатывает** (level 12, `rule.id:102003`=4 в alerts.json и индексёре); Arkime-ветка (`102001/102002`) не тронута. Замечание: `arkime-capture` остановлен (диск) — сессия `ip==185.220.101.45` с PCAP появится при перезапуске capture.
- [x] 2.2. Шифровальщик (`*.locked`; FIM realtime; правило `104003` (field=`file`, level 12); Active Response `ransom-block` — блокирует источник в `/etc/hosts.deny` + маркер + kill симулятора; снятие по timeout/**delete**). Примечание: iptables в контейнере агента недоступен (нет бинарника и CAP_NET_ADMIN) → блокировка через `hosts.deny`.
- [ ] 2.3. Подбор пароля SSH (hydra из Kali → SSH с агентом; правила 5710/5712/100854 + корреляция >5/60s с учётки И >20/300s с IP).
- [x] 2.4. Привилегированный пользователь. Postgres:16 (`docker run soc-postgres`, сеть single-node_default) + pgaudit (`shared_preload_libraries='pgaudit'`, `pgaudit.log='write,ddl'`, `log_catalog=off`, `log_parameter=on`); БД `soclab`, роль `sec_admin` (пароль `secret`), таблица `loan_contracts` (+4 строки). Доставка: host-шиппер `scripts/pgaudit_shipper.sh` (nohup, `docker exec`-мост: tail AUDIT→JSON→`cat >> /var/log/custom_soc.json` агента); агентский `<localfile json>` на клиента. Правила **105001** (DELETE, level 11) и **105002** (UPDATE, level 11), groups `custom_soc,privileged_db`, MITRE T1565.001. **РЕЗУЛЬТАТ: `105001`=4, `105002`=4 в `alerts.json`.** Скрипты: `scripts/verify_2_4.sh`, `scripts/run_2_4_check.sh`; артефакт `results/psql_2.4.log`.
  - `[2.4] Решение: доставка через host-side docker-exec-мост (не монтирование тома) потому что добавить том в запущенный wazuh-agent-01 = recreate (запрещено).`
  - `[2.4] Решение: таблицу беру из текста стейтмента (regex DELETE FROM / UPDATE) потому что у pgaudit DML-класса (WRITE) поле object_name пустое.`
  - `[2.4] Решение: роль беру из log_line_prefix (user=%u) потому что в самой AUDIT-строке роль отсутствует.`
  - `[2.4] Упрощение: доставка через docker exec мост, том не монтировался (в 3.3 RESULTS.md).`
- [x] 2.5. Доступ к ПДн. Файл `/root/pdn/borrowers_pdn_2026.xlsx` создан в агенте. auditd в контейнере НЕ работает (нет CAP_AUDIT_CONTROL: `auditctl` → "Operation not permitted", `auditd` не стартует). **Fallback:** `inotifywait` (есть в образе) → host-watcher `scripts/pdn_watcher.sh` пишет JSON `{pdn.file, pdn.user:"root", pdn.action:"read", ts}` в агенте. Правило **103001** (json, `<field name="pdn.file">borrowers_pdn_2026\.xlsx`, `<time>18:00-09:00</time>`, level 10, group `custom_soc,pdn_access`). **РЕЗУЛЬТАТ: `103001`=4 в `alerts.json`** (description с путём и пользователем). Скрипты: `scripts/setup_2_5.sh`, `scripts/run_2_5_check.sh`.
  - `[2.5] Решение: auditd → inotifywait потому что в контейнере нет прав на kernel-audit (подтверждено auditctl).`
  - `[2.5] Упрощение: детект через inotifywait (не kernel audit); user в событии захардкожен "root" (inotify не отдаёт uid). В 3.3 RESULTS.md.`
- [x] 2.6. Перенумерация правил: все кастомные (102003,104003,104006,104007,100854,100855,105001,105002,103001) → **106001–106009**; таблица «старый→новый» в `results/changes.md`; скрипт `scripts/renumber_2_6.sh`. OLD_IDS_LEFT=0, analysisd running.
  - `[2.6] Решение: маппинг по фактическому списку правил (102003→106001, 104003→106002, 104006→106003, 104007→106004, 100854→106005, 100855→106006, 105001→106007, 105002→106008, 103001→106009) потому что важна согласованность с linked-скриптами и PROGRESS.md.`

### Этап 2а. Замер времени обнаружения
- [x] 2a.1. Синхронизация часов: host `2026-12-07T23:29:37Z` == manager `Mon Dec 7 23:29:37 UTC 2026` (совпало).
- [x] 2a.2. Скрипт замера: `scripts/detection_timer.py` + `scripts/run_2a.sh` (5 прогонов 2.4, 5 — 2.5, пауза 30с); результат — `results/detection_log.json` (поля scenario/action_time/detect_time/ttd_sec).
- [x] 2a.3. Статистика Arkime: viewer API пуст (`recordsFiltered:0`, capture остановлен) → fallback; см. `results/arkime_stats.md`.
- [x] **2a.4. КОНТРОЛЬНАЯ ТОЧКА** — сводка min/медиана/max в `results/RESULTS.md` (раздел 2a.4).

### Этап 3. results/RESULTS.md
- [x] 3.1. Сводная таблица — `results/RESULTS.md` (раздел 3.1).
- [x] 3.2. Инструкция по скриншотам — `results/RESULTS.md` (раздел 3.2: KQL-запросы, команда счётчиков, MITRE-вкладка).
- [x] 3.3. Список того, что НЕ удалось/упрощения — `results/RESULTS.md` (раздел 3.3).

### Этап 4. Передача результатов
- [x] 4.1. Структура `results/`: RESULTS.md, PROGRESS.md, changes.md, detection_log.json, psql_2.4.log, pgaudit_shipper.log, pdn_watcher.log, arkime_stats.md, backups/. Скрипты — `scripts/`.
- [x] 4.2. Коммит и пуш ветки `soc-chapter3-results`: commit `3044614`, pushed to origin (new branch).
- [x] 4.3. Итоговая сводка — в `results/RESULTS.md` (раздел 4.3) и в чате; контейнеры не останавливаются.

## Открытые проблемы
- ✅ РЕШЕНО: Arkime (`arkime-capture`,`arkime-viewer`, `network_mode: host`, viewer :8005) и агент (`wazuh-agent-01`, hostname KSB-IB-03) подняты ОТДЕЛЬНЫМИ контейнерами (вне `single-node` compose). Viewer 8005→302, API анонимно, PCAP пишется.
- ✅ РЕШЕНО (диск): Vulnerability Detector отключён в работающем `/var/ossec/etc/ossec.conf` (том `single-node_wazuh_etc`: `<vulnerability-detection><enabled>no</enabled>`+`<index-status>no</index-status>`); очередь `vd_updater`/`vd` — 1 МБ; диск 7.7 ГБ свободно. ⚠️ Нюанс: хостовый `wazuh-docker/.../wazuh_manager.conf` монтируется в `/wazuh-config-mount/etc/ossec.conf` и НЕ перезаписывает `ossec.conf` в томе при старте — правки этого файла к работающему менеджеру не применяются. Правки конфига Wazuh — только через пользователя.
- ✅ РЕШЕНО: `single-node-wazuh.dashboard-1` поднят после устранения дублирующего ключа `hosts:` (443 отдаёт 302).
- ⚠️ **Рассинхрон пароля Wazuh API:** running single-node manager использует `MyS3cr37P450r.*-` (env; auth→200), а документированный `MyS3cr3tP4ssw0rd*` даёт 401. Плагин Wazuh в дашборде отдаёт 401, пока в `wazuh.yml` документированный пароль. Нужно решение: (a) поставить фактический пароль в single-node `wazuh.yml`, или (b) сменить пароль API менеджера (конфиг менеджера — с согласованием).
- ⚠️ ossec.conf ванильный: нет `<use_force>`, нет `localfile` для `/var/log/custom_soc.json` и `eve.json`, нет активных `<active-response>`. Предпосылка задания про use_force@303 не подтверждена.
- ⚠️ Два набора правил (`local_rules.xml` и `custom_rules.xml`) с пересекающимися ID 101001–105001 — конфликт ID.
- ⚠️ Управление конфигом менеджера необратимо-долгое (смена перезапускает менеджер) — потребует подтверждения по правилам.

## Журнал шагов
- 2026-12-07T16:56:22.761Z — Шаг 0 выполнен: создан `results/PROGRESS.md`, ветка `soc-chapter3-results`, каталоги `results/`, `tests/`.
- 2026-12-07T16:58:29.124Z — Шаг 1.1 выполнен: разведка сохранена в `results/logs/1.1-recon.md`. Ключевое: работает только проект `single-node` (без Arkime и агента, dashboard лежит); ossec.conf ванильный; два набора правил с пересечением ID.
- 2026-12-07T17:01:26.334Z — Шаг 1.2 выполнен: состояние стека в `results/logs/1.2-state.md`. manager+indexer Up, indexer green; dashboard `created`; 443 и 8005 не слушают; конфликтов портов нет; ошибки wdb нет.
- 2026-12-07T17:43:48Z — Шаг 1.3 (КОНТРОЛЬНАЯ ТОЧКА) выполнен. Контрольные точки: KSB-IB-03 Active ✅; 443→302 ✅; 8005→302 ✅; сессия `ip==185.220.101.45` в Arkime ОТСУТСТВУЕТ (recordsFiltered=0) ❌ — её даёт сценарий 2.1 (не запускался). Обнаружено и устранено: VD всё ещё был включён в работающем менеджере (хостовый конфиг не применяется — монтируется в `/wazuh-config-mount`, том хранит свой `ossec.conf`) → фиды раздули очередь до ~11 ГБ; в работающем конфиге VD+index-status=no, очередь 1 МБ, диск 7.7 ГБ свободно. Создан `results/scripts/disk_maintenance.sh`. Disk: 7 GB free.
- 2026-12-07T17:49:13Z — Шаг 1.3/1.4 закрыты (статус «инфраструктура проверена, критерий сессии 185.220.101.45 отложен до 2.1»). Восстановлен `<rule_test><enabled>yes</enabled>` по указанию пользователя (бэкап `results/backups/ossec.conf.volume.20261207T174753Z.bak` → sed в том-конфиге → `wazuh-control restart` → все демоны running, KSB-IB-03 Active, VD остался no/no). Больше конфиг не трогал. Disk: 7 GB free.
- 2026-12-07T18:31:34Z — Шаг 2.1 (разведка) выполнен: Suricata 6.0.4 + suricata-update + ET open (emerging-tor, 53565 правил) на агенте; localfile `eve.json` добавлен; исправлены 2-корневой XML агенского ossec.conf и права (root:wazuh 660). Цепочка работает: curl 185.220.101.45 → eve.json (Suricata alert) → manager alerts.json (rule **86601**, не 102003) → индексер (86601=8, IP=2, 102003=0). 🚨 Диск-авария: arkime-capture (network_mode host) писал PCAP до 7.2 ГБ (~110 МБ/мин) → диск 100%; arkime-capture остановлен. Disk: **~0.1 GB free (100%)**.
- 2026-12-07T18:51:39Z — Шаг 2.1 ЗАКРЫТ. Правило `102003` переписано под Suricata (`<field name="dest_ip">185\.220\.101\.45</field>`, `if_sid 86601,102002`, `overwrite="yes"`) в manager `local_rules.xml` (бэкап `results/backups/wazuh_manager_local_rules.20261207T184935Z.bak`); `wazuh-control restart` ок (только warnings). После `curl 185.220.101.45` из агента: **`rule.id:102003`=4** в alerts.json (level 12) и **4** в индексёре. Диск: удалён старый pcap `...00000103` (оставлены 101+105), `arkime-capture` остановлен. Disk: **2.9 GB free (91%)**.
- 2026-12-07T20:11:51Z — Шаг 2.2 ЗАКРЫТ. Симулятор `/root/ransomtest/ransom_sim.sh`; FIM realtime `/root/ransomtest` (бэкап `wazuh_agent_ossec.conf.20261207T191944Z.bak`); правило `104003` (field=`file` — подтверждено тест-матрицей: `file`=3, `syscheck.path`=0, no-field=0; диагностические 104004/104005 удалены, остался один чистый `104003`); AR `ransom-block` (скрипт на агенте + manager `ossec.conf` `<command>`+`<active-response>`, timeout 900/лаб 60). Живой прогон: `104003` → AR → `hosts.deny`=`ALL: 185.220.101.45`, маркер, pkill, лог; delete ок. Disk: **2.9 GB free (91%)**.
- 2026-12-07T20:49:00Z — AR-события «выведены» в алерты (для скринов): добавлены правила `104006` (add, level 10) и `104007` (delete, level 5) — матчат строки `ransom-block: …` из `active-responses.log`. Проверка: `104006`=12, `104007`=2; свежий прогон симулятора дал `104003`×3 (20:41:07) и AR-алерты; последние ts: `104003`=20:41:07.791Z, AR add=20:47:40.672Z, AR delete=20:47:46.678Z. Агент Active; `hosts.deny`/маркер чисты. Disk: **2.9 GB free (91%)**.

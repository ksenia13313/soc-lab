# ЗАДАЧА ДЛЯ CLINE: SOC-стенд Wazuh + Arkime (Codespaces, Ubuntu)

Ты — DevSecOps-инженер. Выполняй шаги строго по порядку, после каждого — проверка.
Все файлы уже подготовлены в /workspaces/soc-lab/ — редактируй их, а не пиши с нуля.

## ШАГ 1. Подготовка
1. Клонируй официальный репозиторий Wazuh и возьми из него конфиги сертификатов:
   git clone https://github.com/wazuh/wazuh-docker.git -b v4.12.0
   cp -r wazuh-docker/single-node/config ./
   cp wazuh-docker/single-node/generate-indexer-certs.yml ./
2. docker-compose.yml уже готов: не перезаписывай его. В нём:
   - OPENSEARCH_JAVA_OPTS=-Xms2g -Xmx2g у wazuh.indexer;
   - hostname wazuh-sisnw у менеджера (так менеджер называется в отчёте);
   - сеть soc_net 192.168.164.0/24, менеджер — 192.168.164.10;
   - агент wazuh.agent-01 (hostname KSB-IB-03, IP 192.168.164.29);
   - монтирование ./custom_soc.json в /var/log/custom_soc.json.
   Если пути сертификатов в скачанном config отличаются от томов в compose —
   сверь и поправь пути в compose (не в config).

## ШАГ 2. Запуск
1. bash setup.sh  (внутри: sysctl vm.max_map_count=262144, генерация свежих
   событий через generate_events.py, сертификаты, docker compose up -d)
2. Дождись готовности:
   docker compose ps  — все контейнеры Up (agent может стартовать 2-3 мин из-за apt)
   curl -k -u admin:SecretPassword https://localhost:9200/_cluster/health

## ШАГ 3. Агент и правила
1. Через 3 минуты проверь регистрацию агента:
   docker exec wazuh-manager /var/ossec/bin/agent_control -l
   Ожидание: агент KSB-IB-03 (192.168.164.29) в статусе Active. Если Status
   Never connected — проверь, что агент запущен:
   docker exec wazuh-agent-01 /var/ossec/bin/wazuh-control status
2. Скопируй правила: docker cp local_rules.xml wazuh-manager:/var/ossec/etc/rules/local_rules.xml
3. Проверь в /var/ossec/etc/ossec.conf менеджера блок localfile (log_format json,
   location /var/log/custom_soc.json) ВНУТРИ <ossec_config>. Если нет — добавь.
4. Перезапусти: docker exec wazuh-manager /var/ossec/bin/wazuh-control restart

## ШАГ 4. Проверка доставки событий (критический контроль)
1. Подкинь тестовое событие и проверь алерт:
   echo '{"win":{"system":{"eventID":"4625","timestamp":"<сейчас UTC>"},"eventdata":{"targetUserName":"test.user","ipAddress":"192.168.164.210"}}}' >> /var/log/custom_soc.json
   docker exec wazuh-manager tail -n 5 /var/ossec/logs/alerts/alerts.json
2. Проверь Indexer: curl -k -u admin:SecretPassword "https://localhost:9200/wazuh-alerts-*/_count" — счётчик > 0.
3. Если алертов нет — diagnostics: права файла (644), блок localfile в ossec.conf,
   логи filebeat (docker exec wazuh-manager tail -n 50 /var/ossec/logs/filebeat_stderr.log).
   Чини до появления алертов, не переходи дальше.

## ШАГ 5. Arkime и трафик
1. Убедись: arkime-db-init завершился (Exit 0), arkime-capture и arkime-viewer Up.
2. python3 generate_pcap.py massive.pcap   (~4.8 ГБ; проверь df -h)
3. sudo tcpreplay -i eth0 --topspeed massive.pcap
4. Проверь сессию: curl -s -u admin:admin "http://localhost:8005/api/sessions?expression=ip==%22185.220.101.45%22" | head -c 500
   Должна появиться сессия 192.168.164.146:51842 -> 185.220.101.45:443, ~4.8 ГБ.

## ШАГ 6. Скриншоты через Playwright MCP (инструменты browser_*)
Если инструменты недоступны — остановись и сообщи, что нужно подключить MCP-сервер.
1. browser_navigate → https://localhost:5601 (принять самоподписанный сертификат,
   если спросит). Вход: admin / SecretPassword.
2. Скриншот 1 — страница Modules (карточка агентов: Total/Active agents).
3. Скриншот 2 — Security events → Events: сними фильтры manager.name и
   rule.groups, диапазон Last 24 hours, Refresh. Должны быть видны события
   правил 101001/101002 (i.ivanov) и других сценариев.
4. Скриншот 3 — Dashboard Management → Dev Tools: запрос
   GET wazuh-alerts-*/_search {"query":{"bool":{"filter":[{"term":{"rule.id":"101002"}}]}}}
5. Скриншот 4 — Arkime: http://localhost:8005, вход admin/admin, список сессий
   с сессией на 185.220.101.45.
Все скриншоты сохраняй в /workspaces/soc-lab/screenshots/.

## ШАГ 7. Отчёт
Выведи в чат:
- URL и логины: Wazuh Dashboard (https://localhost:5601, admin/SecretPassword),
  Arkime (http://localhost:8005, admin/admin), Wazuh API (https://localhost:55000,
  wazuh-wui/MyS3cr3tP4ssw0rd*);
- статус агента KSB-IB-03;
- количество алертов по каждому правилу 101001, 101002, 102001-102003, 103001, 104001, 105001;
- список сохранённых скриншотов.

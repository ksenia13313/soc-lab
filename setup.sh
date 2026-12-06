#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"

# 1. Ядро для Indexer (обязательно до запуска контейнеров)
sudo sysctl -w vm.max_map_count=262144

# 2. Свежие события с актуальными timestamp
python3 generate_events.py
sudo cp /tmp/custom_soc.json /var/log/custom_soc.json
sudo chmod 644 /var/log/custom_soc.json

# 3. Зависимости для генерации трафика
python3 -m pip install --quiet scapy
sudo apt-get update -qq && sudo apt-get install -y -qq tcpreplay >/dev/null

# 4. Сертификаты (если ещё не сгенерированы) и запуск стека
if [ ! -d config/wazuh_indexer_ssl_certs ]; then
  docker compose -f generate-indexer-certs.yml run --rm generator
fi
docker compose up -d
echo "[+] Ждите ~90 секунд, затем: docker compose ps"

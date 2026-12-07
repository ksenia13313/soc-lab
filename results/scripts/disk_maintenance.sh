#!/bin/bash
set -e
AVAIL_KB=$(df --output=avail -k / | tail -1)
AVAIL_GB=$((AVAIL_KB / 1024 / 1024))
echo "Free: ${AVAIL_GB}GB"
if [ "$AVAIL_GB" -lt 2 ]; then
  echo "=== Low disk: cleaning ==="
  find /tmp -type f -mtime +1 -delete 2>/dev/null || true
  docker builder prune -af >/dev/null 2>&1 || true
  # Защита от повторного раздувания очереди VD:
  VD_SIZE=$(docker exec single-node-wazuh.manager-1 du -sm /var/ossec/queue/vd_updater 2>/dev/null | cut -f1)
  if [ -n "$VD_SIZE" ] && [ "$VD_SIZE" -gt 1000 ]; then
    echo "VD queue regrown to ${VD_SIZE}MB — stopping manager, cleaning, restarting"
    docker stop single-node-wazuh.manager-1
    docker run --rm -v single-node_wazuh_queue:/q alpine sh -c 'rm -rf /q/vd_updater/* /q/vd/*'
    docker start single-node-wazuh.manager-1
  fi
  df -h /
fi

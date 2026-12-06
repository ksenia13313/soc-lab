# SOC-лаборатория: Wazuh + Arkime (Codespaces)

## Порядок действий
1. Скопируйте файлы этой папки в /workspaces/soc-lab/
2. Подключите к Cline Playwright MCP (ниже) — иначе скриншоты ИИ не сделает.
3. Дайте Cline файл cline-task.md как задачу (в чат Cline или через @ в режиме Plan).
4. Два скриншота останутся за вами: открыть local_rules.xml и active-responses.log
   в редакторе VS Code и снять экран — это последнее, что требует GUI редактора.

## Доступы
- Wazuh Dashboard: https://localhost:5601 — логин admin, пароль SecretPassword
- Arkime: http://localhost:8005 — логин admin, пароль admin (сменить после входа)
- Wazuh API: https://localhost:55000 — wazuh-wui / MyS3cr3tP4ssw0rd*

## MCP для Cline: Playwright (даёт агенту браузер и скриншоты)
Требуется Node.js (в Codespaces предустановлен).
Cline → Settings → MCP Servers → Configure → добавить:

{
  "mcpServers": {
    "playwright": {
      "command": "npx",
      "args": ["-y", "@playwright/mcp@latest", "--config", "/workspaces/soc-lab/mcp-playwright.json"],
      "autoApprove": ["browser_navigate", "browser_click", "browser_type",
                      "browser_snapshot", "browser_take_screenshot", "browser_wait_for"]
    }
  }
}

Файл mcp-playwright.json (рядом):

{
  "browser": {
    "launchOptions": { "ignoreHTTPSErrors": true, "args": ["--ignore-certificate-errors"] }
  }
}

Инструменты MCP, которые использует Cline: browser_navigate, browser_click,
browser_type, browser_take_screenshot (сохраняет файл скриншота), browser_snapshot.

## Если что-то не завелось (шпаргалка)
- vm.max_map_count: sudo sysctl -w vm.max_map_count=262144 (до docker compose up)
- Не читается custom_soc.json: проверь права 644 и что событие появляется в
  alerts.json менеджера; после правки ossec.conf — restart менеджера.
- Dashboard пуст: проверь фильтр времени (Last 7 days), индекс-паттерн wazuh-alerts-*,
  кнопку Refresh field list в настройках паттерна.
- Arkime не видит трафик: docker logs arkime-capture; проверь, что tcpreplay играл
  на eth0 в момент работы capture; endpoint /api/sessions вместо ручного поиска.
- Диск: massive.pcap ~5 ГБ, в Codespaces проверь df -h до генерации.

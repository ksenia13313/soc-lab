#!/usr/bin/env python3
"""
Генерация .pcap: фоновый трафик + одна крупная сессия
192.168.164.146:51842 -> 185.220.101.45:443 суммарным объемом ~4.8 ГБ (на проводе).
Скрипт использует scapy для сборки шаблона пакета, но пишет повторяющиеся пакеты
быстрой побайтовой записью (patch IP.id / TCP.seq) — иначе 3+ млн пакетов
через scapy займут часы.
Установка зависимостей: pip install scapy
Запуск: python3 generate_pcap.py massive.pcap
Проигрывание: sudo tcpreplay -i eth0 --topspeed massive.pcap
"""
import struct, sys
from scapy.all import IP, TCP, Ether, PcapWriter

PCAP_FILE = sys.argv[1] if len(sys.argv) > 1 else "massive.pcap"
TARGET_WIRE_BYTES = 4_800_000_000  # ~4.8 ГБ на проводе
PKT_PAYLOAD = 1460
HDRS = 14 + 20 + 32               # Ethernet + IP + TCP (с опциями)
PER_PKT = HDRS + PKT_PAYLOAD + 16 # 16 байт — запись pcap per-packet

SRC_IP, SRC_PORT = "192.168.164.146", 51842
DST_IP, DST_PORT = "185.220.101.45", 443

def ip2b(ip):
    return bytes(int(x) for x in ip.split("."))

# --- шаблон пакета данных крупной сессии ---
payload = bytes((i % 256) for i in range(PKT_PAYLOAD))
pkt = (Ether() / IP(src=SRC_IP, dst=DST_IP, ttl=64) /
       TCP(sport=SRC_PORT, dport=DST_PORT, flags="PA", window=64240) / payload)
template = bytes(pkt)
assert len(template) == HDRS + PKT_PAYLOAD, len(template)
# позиции полей в сериализованном пакете
IP_ID_OFF = 14 + 4          # поле id IP-заголовка
TCP_SEQ_OFF = 14 + 20 + 4   # поле seq TCP-заголовка
TCP_CHK_OFF = 14 + 20 + 16  # checksum TCP (обнуляем — capture её не проверяет)

n_main = TARGET_WIRE_BYTES // PER_PKT
print(f"[*] Крупная сессия: {n_main} пакетов, размер файла ~{n_main*PER_PKT/1e9:.2f} ГБ")

writer = PcapWriter(PCAP_FILE, append=False, sync=False, linktype=1)

seq = 1000
for i in range(n_main):
    b = bytearray(template)
    struct.pack_into("!H", b, IP_ID_OFF, i & 0xFFFF)
    struct.pack_into("!I", b, TCP_SEQ_OFF, seq & 0xFFFFFFFF)
    struct.pack_into("!H", b, TCP_CHK_OFF, 0)
    seq += PKT_PAYLOAD
    writer.write(bytes(b))
    if i % 200_000 == 0:
        print(f"    {i}/{n_main} пакетов...", flush=True)

# --- фоновый трафик: короткие сессии между случайными узлами ---
import random
random.seed(42)
bg_hosts = [f"192.168.164.{n}" for n in (11, 22, 33, 44, 55, 66, 77)]
n_bg = 2000
for i in range(n_bg):
    s = random.choice(bg_hosts)
    d = random.choice([h for h in bg_hosts if h != s])
    sp, dp = random.randint(1024, 65000), random.choice([80, 443, 22, 445])
    b = bytearray(bytes(Ether() / IP(src=s, dst=d, ttl=64) /
                        TCP(sport=sp, dport=dp, flags="PA", window=64240) /
                        bytes(random.getrandbits(8) for _ in range(random.randint(64, 512)))))
    struct.pack_into("!H", b, IP_ID_OFF, i & 0xFFFF)
    writer.write(bytes(b))

writer.close()
import os
print(f"[+] Готово: {PCAP_FILE}, размер {os.path.getsize(PCAP_FILE)/1e9:.2f} ГБ")

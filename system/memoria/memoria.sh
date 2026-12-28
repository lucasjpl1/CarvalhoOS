#!/bin/sh
# Memória comprimida (zram): guarda até metade da RAM a mais, sem gastar o cartão SD.
# Chamado no boot por carvalho-memoria.service.
set -e
grep -q '^/dev/zram' /proc/swaps && exit 0 # o sistema já tem a dele
modprobe zram
kb=$(awk '/^MemTotal:/{print int($2 / 2)}' /proc/meminfo)
for tipo in lz4 zstd lzo-rle; do
    d=$(zramctl --find --size "${kb}KiB" --algorithm "$tipo" 2>/dev/null) && break
done
mkswap "$d" >/dev/null
swapon -p 100 "$d"
echo 100 >/proc/sys/vm/swappiness  # comprimir é mais barato que reler do cartão
echo 0 >/proc/sys/vm/page-cluster

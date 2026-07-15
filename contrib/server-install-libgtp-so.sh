#!/bin/bash
set -euo pipefail

SRC=/usr/lib/libgtp.so.11.1.0
DSTDIR=/lib/x86_64-linux-gnu

if [ ! -f "$SRC" ]; then
	echo "missing patched lib at $SRC"
	exit 1
fi

cp -a "$SRC" "$DSTDIR/libgtp.so.11.1.0"
ln -sfn libgtp.so.11.1.0 "$DSTDIR/libgtp.so.11"
ln -sfn libgtp.so.11.1.0 "$DSTDIR/libgtp.so"
ldconfig

systemctl restart osmo-sgsn
sleep 4

echo "SERVICE=$(systemctl is-active osmo-sgsn)"
ps -C osmo-sgsn -o pid,pcpu,pmem,rss,etime,cmd
ldd /usr/bin/osmo-sgsn | grep gtp

if strings "$DSTDIR/libgtp.so.11" | grep -q 'Unsuccessful Context Response'; then
	echo "LIBGTP_PATCH=ok"
else
	echo "LIBGTP_PATCH=missing"
	exit 1
fi

PID=$(pgrep -nx osmo-sgsn)
grep libgtp "/proc/$PID/maps" | head -3

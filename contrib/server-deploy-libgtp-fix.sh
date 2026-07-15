#!/bin/bash
# Build patched libgtp from arayeji/osmo-ggsn and restart osmo-sgsn.
set -euo pipefail

REPO=/opt/osmo-ggsn

if [ ! -d "$REPO/.git" ]; then
	git clone https://github.com/arayeji/osmo-ggsn.git "$REPO"
fi

cd "$REPO"
git remote set-url origin https://github.com/arayeji/osmo-ggsn.git
git fetch origin master
git reset --hard origin/master
echo "GGSN_COMMIT=$(git log -1 --oneline)"

export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq build-essential autoconf automake libtool pkg-config \
	libosmocore-dev 2>/dev/null || true

if [ ! -x configure ]; then
	autoreconf -fi
fi

./configure --prefix=/usr
make -j"$(nproc)" -C gtp
make -C gtp install

# Debian/Ubuntu loads from multiarch path; mirror the patched .so there.
if [ -d /lib/x86_64-linux-gnu ]; then
	cp -a /usr/lib/libgtp.so.11.1.0 /lib/x86_64-linux-gnu/libgtp.so.11.1.0
	ln -sfn libgtp.so.11.1.0 /lib/x86_64-linux-gnu/libgtp.so.11
	ln -sfn libgtp.so.11.1.0 /lib/x86_64-linux-gnu/libgtp.so
fi

ldconfig
apt-mark hold libgtp11 libgtp-dev 2>/dev/null || true

systemctl restart osmo-sgsn
sleep 4

echo "SERVICE=$(systemctl is-active osmo-sgsn)"
ps -C osmo-sgsn -o pid,pcpu,pmem,rss,etime,cmd
# Size jump vs stock 1.14 package (~113k) verifies our build is loaded.
SIZE=$(stat -c%s /lib/x86_64-linux-gnu/libgtp.so.11.1.0 2>/dev/null || stat -c%s /usr/lib/libgtp.so.11.1.0)
echo "LIBGTP_SIZE=$SIZE"
if [ "$SIZE" -gt 140000 ]; then
	echo "LIBGTP_PATCH=ok"
else
	echo "LIBGTP_PATCH=missing"
	exit 1
fi

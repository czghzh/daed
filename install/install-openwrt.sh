#!/bin/sh
# One-line installer for czghzh/daed on OpenWrt / ImmortalWrt routers.
# Usage:
#   wget -qO- https://raw.githubusercontent.com/czghzh/daed/main/install/install-openwrt.sh | sh
# Or via GitHub mirror (recommended in mainland China):
#   wget -qO- https://v4.gh-proxy.org/https://raw.githubusercontent.com/czghzh/daed/main/install/install-openwrt.sh | sh
# Optional environment variables:
#   DAED_TAG=v2.1.3-czghzh.3   Release tag to install
#   GH_MIRROR=https://...      Force a specific URL prefix before https://github.com/...

set -eu

REPO="czghzh/daed"
DAED_TAG="${DAED_TAG:-v2.1.3-czghzh.3}"
GH_MIRROR="${GH_MIRROR:-}"
DEFAULT_MIRRORS="https://v4.gh-proxy.org/ https://ghproxy.net/"

log() {
	printf '[daed-install] %s\n' "$*"
}

fail() {
	printf '[daed-install] ERROR: %s\n' "$*" >&2
	exit 1
}

fetch_once() {
	url="$1"
	dest="$2"
	if command -v curl >/dev/null 2>&1; then
		curl -fSL --connect-timeout 10 --max-time 180 --retry 2 -o "$dest" "$url"
	elif command -v uclient-fetch >/dev/null 2>&1; then
		uclient-fetch -T 15 -O "$dest" "$url"
	elif command -v wget >/dev/null 2>&1; then
		wget -T 15 -O "$dest" "$url"
	else
		fail "No curl, uclient-fetch, or wget found"
	fi
}

is_hex64() {
	printf '%s' "$1" | grep -Eq '^[0-9a-fA-F]{64}$'
}

[ "$(id -u)" -eq 0 ] || fail "Please run as root"

ARCH_RAW="$(uname -m)"
case "$ARCH_RAW" in
	aarch64|arm64)
		ASSET="daed-linux-arm64.gz"
		;;
	x86_64|amd64)
		ASSET="daed-linux-amd64.gz"
		;;
	*)
		fail "Unsupported architecture: $ARCH_RAW (supported: aarch64/arm64, x86_64/amd64)"
		;;
esac

if [ ! -e /sys/kernel/btf/vmlinux ]; then
	log "WARNING: /sys/kernel/btf/vmlinux not found; daed requires CONFIG_DEBUG_INFO_BTF=y in kernel"
fi

# Step 1: Install LuCI UI, kmod dependencies, init script, and geodata packages.
log "Installing dependencies and LuCI packages..."
if command -v apk >/dev/null 2>&1; then
	apk update
	apk add luci-app-daed luci-i18n-daed-zh-cn
elif command -v opkg >/dev/null 2>&1; then
	opkg update
	opkg install luci-app-daed luci-i18n-daed-zh-cn
else
	fail "Neither apk nor opkg found"
fi

# Step 2: Download fixed daed binary with automatic mirror fallback and SHA-256 check.
TMP_DIR="$(mktemp -d /tmp/daed-install.XXXXXX)"
cleanup() {
	rm -rf "$TMP_DIR"
	rm -f /usr/bin/daed.tmp
}
trap cleanup EXIT INT TERM

ORIG_BASE="https://github.com/${REPO}/releases/download/${DAED_TAG}"
if [ -n "$GH_MIRROR" ]; then
	PREFIXES="$GH_MIRROR"
else
	PREFIXES="__DIRECT__ $DEFAULT_MIRRORS"
fi

WANT_SHA=""
ACTIVE_TOKEN="__DIRECT__"
for token in $PREFIXES; do
	prefix="$token"
	[ "$prefix" = "__DIRECT__" ] && prefix=""
	sha_url="${prefix}${ORIG_BASE}/SHA256SUMS"
	log "Fetching SHA256SUMS from ${sha_url}..."
	rm -f "${TMP_DIR}/SHA256SUMS"
	if fetch_once "$sha_url" "${TMP_DIR}/SHA256SUMS"; then
		candidate="$(awk -v f="$ASSET" '$2 == f {print $1; exit}' "${TMP_DIR}/SHA256SUMS" 2>/dev/null || true)"
		if is_hex64 "$candidate"; then
			WANT_SHA="$candidate"
			ACTIVE_TOKEN="$token"
			break
		fi
		log "Invalid SHA256SUMS content from ${sha_url}, trying next source..."
	else
		log "Failed to fetch SHA256SUMS from ${sha_url}, trying next source..."
	fi
done

[ -n "$WANT_SHA" ] || fail "Failed to fetch valid SHA256SUMS from all sources"

DOWNLOAD_OK=0
# Prefer the source that already succeeded for SHA256SUMS, then fall back if needed.
ORDERED_TOKENS="$ACTIVE_TOKEN"
for token in $PREFIXES; do
	[ "$token" = "$ACTIVE_TOKEN" ] && continue
	ORDERED_TOKENS="$ORDERED_TOKENS $token"
done

for token in $ORDERED_TOKENS; do
	prefix="$token"
	[ "$prefix" = "__DIRECT__" ] && prefix=""
	bin_url="${prefix}${ORIG_BASE}/${ASSET}"
	log "Downloading ${ASSET} (${DAED_TAG}) from ${bin_url}..."
	rm -f "${TMP_DIR}/${ASSET}"
	if fetch_once "$bin_url" "${TMP_DIR}/${ASSET}"; then
		GOT_SHA="$(sha256sum "${TMP_DIR}/${ASSET}" | awk '{print $1}')"
		if [ "$GOT_SHA" = "$WANT_SHA" ]; then
			log "SHA256 verified: ${GOT_SHA}"
			DOWNLOAD_OK=1
			break
		fi
		log "SHA256 mismatch from ${bin_url} (got ${GOT_SHA}, want ${WANT_SHA}), trying next source..."
	else
		log "Download failed from ${bin_url}, trying next source..."
	fi
done

[ "$DOWNLOAD_OK" -eq 1 ] || fail "Failed to download verified ${ASSET} from all sources"

# Step 3: Stop running service and install verified binary atomically.
if [ -x /etc/init.d/daed ]; then
	/etc/init.d/daed stop 2>/dev/null || true
fi

log "Installing /usr/bin/daed..."
gzip -dc "${TMP_DIR}/${ASSET}" > /usr/bin/daed.tmp
rm -f "${TMP_DIR}/${ASSET}"
chmod 0755 /usr/bin/daed.tmp
mv /usr/bin/daed.tmp /usr/bin/daed

VER_OUT="$(/usr/bin/daed --version 2>&1 || true)"
log "Installed: ${VER_OUT}"

# Step 4: Link geodata into /etc/daed if not already customized.
mkdir -p /etc/daed
for dat in geoip.dat geosite.dat; do
	if [ ! -e "/etc/daed/${dat}" ] && [ -e "/usr/share/daed/${dat}" ]; then
		ln -sf "/usr/share/daed/${dat}" "/etc/daed/${dat}"
	fi
done

# Step 5: Apply low-memory Go heap soft limit on <= 600 MiB routers.
MEM_KB="$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo 2>/dev/null || echo 0)"
if [ "$MEM_KB" -gt 0 ] && [ "$MEM_KB" -le 614400 ] && [ -f /etc/init.d/daed ]; then
	if ! grep -q "GOMEMLIMIT" /etc/init.d/daed; then
		log "Detected <=600MiB RAM (${MEM_KB} kB); setting GOMEMLIMIT=75MiB in /etc/init.d/daed..."
		awk '/procd_set_param respawn/{print; print "\tprocd_set_param env GOMEMLIMIT=75MiB"; next}1' \
			/etc/init.d/daed > "${TMP_DIR}/daed.init"
		chmod 0755 "${TMP_DIR}/daed.init"
		mv "${TMP_DIR}/daed.init" /etc/init.d/daed
	fi
fi

# Step 6: Preserve config across sysupgrade and enable service.
if [ -f /etc/sysupgrade.conf ]; then
	grep -qxF "/etc/daed" /etc/sysupgrade.conf || echo "/etc/daed" >> /etc/sysupgrade.conf
fi

uci set daed.config.enabled='1'
uci commit daed
/etc/init.d/daed enable
/etc/init.d/daed restart

log "Waiting 5s for daed to load eBPF..."
sleep 5

if pgrep -x daed >/dev/null 2>&1 || pidof daed >/dev/null 2>&1; then
	log "daed is running! Web panel: http://<router-ip>:2023"
else
	log "WARNING: daed process not detected after start; check /var/log/daed/daed.log"
	exit 1
fi

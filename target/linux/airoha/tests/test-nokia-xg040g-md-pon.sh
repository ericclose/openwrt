#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/../../../.." && pwd)"
AIROHA_DIR="$ROOT_DIR/target/linux/airoha"

assert_file() {
	[ -f "$1" ] || { echo "FAIL: missing file $1" >&2; exit 1; }
}

assert_grep() {
	grep -q -- "$1" "$2" || { echo "FAIL: pattern '$1' not found in $2" >&2; exit 1; }
}

# 1. Kernel 6.18 PON & PPE offload patches
assert_file "$AIROHA_DIR/patches-6.18/202-28-pinctrl-airoha-an7581-split-pon-tx-disable-gpio.patch"
assert_file "$AIROHA_DIR/patches-6.18/608-net-pcs-airoha-add-AN7581-PON-line-modes.patch"
assert_file "$AIROHA_DIR/patches-6.18/922-net-airoha-add-AN7581-PON-data-and-control-paths.patch"
assert_file "$AIROHA_DIR/patches-6.18/925-net-airoha-add-PON-PPE-offload-metadata.patch"
assert_file "$AIROHA_DIR/patches-6.18/926-net-airoha-npu-bound-mailbox-wait.patch"
assert_file "$AIROHA_DIR/patches-6.18/928-net-airoha-expose-PPE-bind-rate-threshold.patch"
assert_file "$AIROHA_DIR/patches-6.18/930-net-airoha-fix-native-l2b-entry-layout.patch"

# 2. DTS nodes & USB upstream preservation
assert_grep 'xpon_mac: ethernet@1fb64000' "$AIROHA_DIR/dts/an7581.dtsi"
assert_grep 'pon_calibration: calibration@2' "$AIROHA_DIR/dts/an758x-nokia_xg-040g-ubi-parts.dtsi"
assert_grep 'pon_serial: pon-serial@1a' "$AIROHA_DIR/dts/an758x-nokia_xg-040g-ubi-parts.dtsi"
assert_grep 'pon_calibration: calibration@2' "$AIROHA_DIR/dts/an758x-nokia_xg-040g-stock-parts.dtsi"
assert_grep 'pon_serial: pon-serial@1a' "$AIROHA_DIR/dts/an758x-nokia_xg-040g-stock-parts.dtsi"
assert_grep 'airoha,pon-data-path;' "$AIROHA_DIR/dts/an758x-nokia_xg-040g-common.dtsi"
assert_grep 'compatible = "airoha,en7572";' "$AIROHA_DIR/dts/an7581-nokia_xg-040g-md-common.dtsi"
assert_grep 'tx-disable-gpios = <&en7581_pinctrl 38 GPIO_ACTIVE_HIGH>;' "$AIROHA_DIR/dts/an7581-nokia_xg-040g-md-common.dtsi"
assert_grep 'linux,default-trigger = "pon0-registration";' "$AIROHA_DIR/dts/an7581-nokia_xg-040g-md-common.dtsi"
assert_grep 'linux,default-trigger = "pon0-los";' "$AIROHA_DIR/dts/an7581-nokia_xg-040g-md-common.dtsi"
assert_grep 'linux,default-trigger = "pon0-online";' "$AIROHA_DIR/dts/an7581-nokia_xg-040g-md-common.dtsi"
assert_grep 'gpio = <&en7581_pinctrl 24 GPIO_ACTIVE_HIGH>;' "$AIROHA_DIR/dts/an7581-nokia_xg-040g-md-common.dtsi"

# 3. Board identity & uci-defaults scripts
assert_file "$AIROHA_DIR/base-files/etc/board.d/03_pon_data"
sh -n "$AIROHA_DIR/base-files/etc/board.d/03_pon_data"
assert_grep 'nokia-ri-v1' "$AIROHA_DIR/base-files/etc/board.d/03_pon_data"
assert_file "$AIROHA_DIR/base-files/etc/uci-defaults/99_nokia_xg040g_md_defaults"
sh -n "$AIROHA_DIR/base-files/etc/uci-defaults/99_nokia_xg040g_md_defaults"
assert_grep '/luci-static/material' "$AIROHA_DIR/base-files/etc/uci-defaults/99_nokia_xg040g_md_defaults"
assert_grep '3TN00547HJLI82' "$AIROHA_DIR/base-files/etc/uci-defaults/99_nokia_xg040g_md_defaults"

# 4. Feeds & device packages
assert_grep 'pon_drivers' "$ROOT_DIR/feeds.conf.default"
assert_grep 'pon_userspace' "$ROOT_DIR/feeds.conf.default"
assert_grep 'kmod-airoha-en7572' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'kmod-airoha-xpon' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'airoha-ponctl' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'airoha-pond' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'airoha-pon-debug' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'luci-theme-material' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'luci-app-pon' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'luci-app-iptv' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'ethtool' "$AIROHA_DIR/image/an7581.mk"

# 5. Hardware alignment scripts (GPHY EEE off & 2.5G thermal guard)
assert_file "$AIROHA_DIR/base-files/etc/init.d/nokia_xg040g_md_hw"
sh -n "$AIROHA_DIR/base-files/etc/init.d/nokia_xg040g_md_hw"
assert_file "$AIROHA_DIR/base-files/etc/init.d/nokia_thermal_guard"
sh -n "$AIROHA_DIR/base-files/etc/init.d/nokia_thermal_guard"
assert_file "$AIROHA_DIR/base-files/usr/sbin/nokia-thermal-guard"
sh -n "$AIROHA_DIR/base-files/usr/sbin/nokia-thermal-guard"

# Functional hysteresis unit test for nokia-thermal-guard (83C downgrade / 78C restore)
TMP_TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_TEST_DIR"' EXIT
MOCK_TEMP="$TMP_TEST_DIR/temp"
MOCK_STATE="$TMP_TEST_DIR/state"
MOCK_LOG="$TMP_TEST_DIR/ethtool.log"
MOCK_ETHTOOL="$TMP_TEST_DIR/mock-ethtool"
cat > "$MOCK_ETHTOOL" <<'EOF'
#!/bin/sh
echo "$*" >> "$MOCK_LOG"
EOF
chmod +x "$MOCK_ETHTOOL"
export MOCK_LOG

echo 70000 > "$MOCK_TEMP"
THERMAL_ZONE="$MOCK_TEMP" STATE_FILE="$MOCK_STATE" ETHTOOL_CMD="$MOCK_ETHTOOL" \
	"$AIROHA_DIR/base-files/usr/sbin/nokia-thermal-guard" --once
[ ! -f "$MOCK_LOG" ] || { echo "FAIL: should not throttle at 70C" >&2; exit 1; }

echo 83000 > "$MOCK_TEMP"
THERMAL_ZONE="$MOCK_TEMP" STATE_FILE="$MOCK_STATE" ETHTOOL_CMD="$MOCK_ETHTOOL" \
	"$AIROHA_DIR/base-files/usr/sbin/nokia-thermal-guard" --once
grep -q -- "-s lan1 advertise 0x02c" "$MOCK_LOG" || { echo "FAIL: did not downgrade to 1G at 83C" >&2; exit 1; }

echo 80000 > "$MOCK_TEMP"
THERMAL_ZONE="$MOCK_TEMP" STATE_FILE="$MOCK_STATE" ETHTOOL_CMD="$MOCK_ETHTOOL" \
	"$AIROHA_DIR/base-files/usr/sbin/nokia-thermal-guard" --once
[ "$(wc -l < "$MOCK_LOG" | tr -d ' ')" = "1" ] || { echo "FAIL: hysteresis violated at 80C" >&2; exit 1; }

echo 78000 > "$MOCK_TEMP"
THERMAL_ZONE="$MOCK_TEMP" STATE_FILE="$MOCK_STATE" ETHTOOL_CMD="$MOCK_ETHTOOL" \
	"$AIROHA_DIR/base-files/usr/sbin/nokia-thermal-guard" --once
grep -q -- "-s lan1 advertise 0x80000000002c" "$MOCK_LOG" || { echo "FAIL: did not restore 2.5G at 78C" >&2; exit 1; }

# 6. Dual-mode WAN LED auto-switcher checks & functional tests
assert_file "$AIROHA_DIR/base-files/usr/sbin/nokia-wan-led-sync"
sh -n "$AIROHA_DIR/base-files/usr/sbin/nokia-wan-led-sync"
assert_file "$AIROHA_DIR/base-files/etc/hotplug.d/iface/95-nokia-wan-led"
sh -n "$AIROHA_DIR/base-files/etc/hotplug.d/iface/95-nokia-wan-led"

MOCK_LED="$TMP_TEST_DIR/led"
mkdir -p "$MOCK_LED"
MOCK_UCI="$TMP_TEST_DIR/mock-uci"
cat > "$MOCK_UCI" <<'EOF'
#!/bin/sh
case "$*" in
*"show system"*) echo "${MOCK_SYSTEM_UCI:-}" ;;
*"get network.wan.proto"*) echo "${MOCK_WAN_PROTO:-}" ;;
*"get network.wan.disabled"*) echo "${MOCK_WAN_DISABLED:-0}" ;;
esac
EOF
chmod +x "$MOCK_UCI"

# Case A: Bridge mode (proto=none) -> pon0-online
BOARD_NAME="nokia,xg-040g-md-ubi" LED_PATH="$MOCK_LED" UCI_CMD="$MOCK_UCI" \
	MOCK_WAN_PROTO="none" "$AIROHA_DIR/base-files/usr/sbin/nokia-wan-led-sync"
[ "$(cat "$MOCK_LED/trigger")" = "pon0-online" ] || { echo "FAIL: bridge mode should set pon0-online" >&2; exit 1; }

# Case B: Router mode (pppoe) DOWN -> none + brightness 0
BOARD_NAME="nokia,xg-040g-md-ubi" LED_PATH="$MOCK_LED" UCI_CMD="$MOCK_UCI" \
	MOCK_WAN_PROTO="pppoe" WAN_UP="0" "$AIROHA_DIR/base-files/usr/sbin/nokia-wan-led-sync"
[ "$(cat "$MOCK_LED/trigger")" = "none" ] && [ "$(cat "$MOCK_LED/brightness")" = "0" ] || { echo "FAIL: router mode DOWN should turn LED off" >&2; exit 1; }

# Case C: Router mode (pppoe) UP -> netdev pppoe-wan link=1 tx=1 rx=1
BOARD_NAME="nokia,xg-040g-md-ubi" LED_PATH="$MOCK_LED" UCI_CMD="$MOCK_UCI" \
	MOCK_WAN_PROTO="pppoe" WAN_UP="1" WAN_L3_DEVICE="pppoe-wan" "$AIROHA_DIR/base-files/usr/sbin/nokia-wan-led-sync"
[ "$(cat "$MOCK_LED/trigger")" = "netdev" ] && [ "$(cat "$MOCK_LED/device_name")" = "pppoe-wan" ] && \
	[ "$(cat "$MOCK_LED/link")" = "1" ] && [ "$(cat "$MOCK_LED/tx")" = "1" ] && [ "$(cat "$MOCK_LED/rx")" = "1" ] || { echo "FAIL: router mode UP should set netdev link+tx+rx" >&2; exit 1; }

# Case D: User explicit override in /etc/config/system -> leave untouched
echo "heartbeat" > "$MOCK_LED/trigger"
BOARD_NAME="nokia,xg-040g-md-ubi" LED_PATH="$MOCK_LED" UCI_CMD="$MOCK_UCI" \
	MOCK_SYSTEM_UCI="system.cfg01.sysfs='green:wan-online'" MOCK_WAN_PROTO="none" \
	"$AIROHA_DIR/base-files/usr/sbin/nokia-wan-led-sync"
[ "$(cat "$MOCK_LED/trigger")" = "heartbeat" ] || { echo "FAIL: should respect user override in /etc/config/system" >&2; exit 1; }

echo "PASS: nokia_xg-040g-md-ubi PON full checks passed"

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

# 1. Kernel 6.18 PON patches
assert_file "$AIROHA_DIR/patches-6.18/202-28-pinctrl-airoha-an7581-split-pon-tx-disable-gpio.patch"
assert_file "$AIROHA_DIR/patches-6.18/608-net-pcs-airoha-add-AN7581-PON-line-modes.patch"
assert_file "$AIROHA_DIR/patches-6.18/922-net-airoha-add-AN7581-PON-data-and-control-paths.patch"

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

# 3. Board identity script
assert_file "$AIROHA_DIR/base-files/etc/board.d/03_pon_data"
sh -n "$AIROHA_DIR/base-files/etc/board.d/03_pon_data"
assert_grep 'nokia-ri-v1' "$AIROHA_DIR/base-files/etc/board.d/03_pon_data"

# 4. Feeds & device packages
assert_grep 'pon_drivers' "$ROOT_DIR/feeds.conf.default"
assert_grep 'pon_userspace' "$ROOT_DIR/feeds.conf.default"
assert_grep 'kmod-airoha-en7572' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'kmod-airoha-xpon' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'airoha-ponctl' "$AIROHA_DIR/image/an7581.mk"
assert_grep 'airoha-pond' "$AIROHA_DIR/image/an7581.mk"

echo "PASS: nokia_xg-040g-md-ubi PON MVP checks passed"

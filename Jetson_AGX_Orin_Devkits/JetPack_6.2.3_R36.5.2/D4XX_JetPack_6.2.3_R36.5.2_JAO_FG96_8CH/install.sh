#!/bin/bash
# ============================================================================
# FG96-8CH + D4xx（D457 / D401）固件升级包
#   适用：JetPack 6.2.3 / L4T R36.5.2 / 内核 5.15.199-tegra 的 AGX Orin + FG96-8CH
#   内容：d4xx / max9295 / max9296 / fzcam 驱动、tegra-camera / videodev /
#         capture-ivc / nvhost-nvcsi，4x / 8x D4xx overlay
#   用法：sudo ./install.sh [--overlay=4x|8x|none] [--no-extlinux]
#   回退：所有被替换文件备份在 /var/backups/fg96-d4xx-<时间戳>/
# ============================================================================
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
ROOTFS="$HERE/rootfs"
KVER_EXPECT=5.15.199-tegra
KVER=$(uname -r)
STAMP=$(date +%Y%m%d-%H%M%S)
BAK=/var/backups/fg96-d4xx-$STAMP
OVERLAY=4x
DO_EXTLINUX=1

for a in "$@"; do
	case "$a" in
		--overlay=*)  OVERLAY="${a#*=}" ;;
		--no-extlinux) DO_EXTLINUX=0 ;;
		*) echo "未知参数: $a"; exit 1 ;;
	esac
done

[ "$(id -u)" = 0 ] || { echo "请用 sudo 运行"; exit 1; }
[ "$KVER" = "$KVER_EXPECT" ] || {
	echo "当前内核 $KVER != 期望 $KVER_EXPECT（包内 ko 的 vermagic 不匹配），终止"; exit 1; }
[ -d "$ROOTFS" ] || { echo "缺少 rootfs/ 目录"; exit 1; }

echo "=============================================================="
echo " FG96-8CH + D4xx 固件升级包"
echo " 内核    : $KVER"
echo " overlay : $OVERLAY"
echo " 备份目录: $BAK"
echo "=============================================================="

mkdir -p "$BAK"
install_file() {
	local rel="$1" src="$ROOTFS/$1" dst="/$1"
	[ -f "$src" ] || { echo "!! 包内缺少 $rel"; exit 1; }
	if [ -f "$dst" ] && [ ! -f "$BAK/$rel" ]; then
		mkdir -p "$BAK/$(dirname "$rel")"
		cp -a "$dst" "$BAK/$rel"
	fi
	mkdir -p "$(dirname "$dst")"
	cp -f "$src" "$dst"
	echo "   install $dst"
}

M="lib/modules/$KVER"
for f in \
	"$M/updates/drivers/media/i2c/d4xx.ko" \
	"$M/updates/drivers/media/i2c/max9295.ko" \
	"$M/updates/drivers/media/i2c/max9296.ko" \
	"$M/updates/drivers/media/i2c/fzcam.ko" \
	"$M/updates/drivers/media/platform/tegra/camera/tegra-camera.ko" \
	"$M/kernel/drivers/media/v4l2-core/videodev.ko" \
	"$M/updates/drivers/platform/tegra/rtcpu/capture-ivc.ko" \
	"$M/updates/drivers/video/tegra/host/nvcsi/nvhost-nvcsi-t194.ko" ; do
	install_file "$f"
done

echo "== 安装 overlay 到 /boot"
cp -f "$ROOTFS/boot/tegra234-p3737-camera-4xd4xx-fg96-8ch-overlay.dtbo" /boot/ 2>/dev/null || true
cp -f "$ROOTFS/boot/tegra234-p3737-camera-8xd4xx-fg96-8ch-overlay.dtbo" /boot/ 2>/dev/null || true

echo "== depmod"
depmod -a "$KVER"

if [ "$DO_EXTLINUX" = 1 ] && [ "$OVERLAY" != none ]; then
	case "$OVERLAY" in
		4x) HDR="Jetson Camera FG96_8CH_D457x4" ;;
		8x) HDR="Jetson Camera FG96_8CH_D457x8" ;;
		*)  echo "--overlay 只能是 4x | 8x | none"; exit 1 ;;
	esac
	echo "== 选择 overlay: $HDR"
	/opt/nvidia/jetson-io/config-by-hardware.py -n 2="$HDR" || \
		echo "!! jetson-io 选择失败，请手动编辑 /boot/extlinux/extlinux.conf 的 OVERLAYS"
fi

echo "=============================================================="
echo " 完成，请 reboot 生效"
echo " 回退：cp -a $BAK/* /  然后 reboot"
echo "=============================================================="

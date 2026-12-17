#!/usr/bin/env bash
# FaceTime HD 摄像头 —— 重装系统后的一键恢复脚本
# 用法: sudo bash restore.sh
#
# 特点: 固件与驱动源码来自随附的离线备份包，不依赖 GitHub；
#       DKMS 会针对当前内核重新编译，因此重装后内核版本变化也能适配。
# 前提: 把整个 facetimehd-offline-kit 目录保存到网盘/U盘，重装后拷回任意位置运行。

set -uo pipefail

log()  { printf '\n[restore] %s\n' "$*"; }
warn() { printf '\n[警告] %s\n' "$*" >&2; }
die()  { printf '\n[错误] %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "需要 root 权限，请用 sudo 运行本脚本。"

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PAYLOAD="$KIT_DIR/payload/facetimehd-payload.tar.gz"
KVER=$(uname -r)

[ -f "$PAYLOAD" ] || die "找不到离线备份包: $PAYLOAD"

log "当前内核: $KVER"
log "0/5 校验备份包完整性"
EXPECTED="60909a7484cf31aefb36f6700f42b5507d1ec919de3a59f09027da095ce39565"
ACTUAL=$(sha256sum "$PAYLOAD" | awk '{print $1}')
if [ "$ACTUAL" = "$EXPECTED" ]; then
  log "校验通过"
else
  warn "校验值不匹配（备份包可能损坏），仍尝试继续"
fi

log "1/5 安装编译依赖（需要 apt 源可用，无需 GitHub）"
apt-get update || warn "apt-get update 失败，继续尝试安装"
DEBIAN_FRONTEND=noninteractive apt-get install -y \
  build-essential dkms kmod "linux-headers-$KVER" \
  || die "依赖安装失败，请检查 apt 源与网络"

log "2/5 从离线包恢复固件与驱动源码"
tar -xzf "$PAYLOAD" -C /
ls -l /usr/lib/firmware/facetimehd/firmware.bin || die "固件恢复失败"
[ -f /usr/src/facetimehd-0.7.0.1/dkms.conf ] || die "驱动源码恢复失败"
log "固件与源码已就位"

log "3/5 用 DKMS 针对当前内核编译并安装"
# 若系统里残留同名旧条目，先清理，避免版本冲突
dkms remove -m facetimehd -v 0.7.0.1 --all >/dev/null 2>&1 || true
dkms add    -m facetimehd -v 0.7.0.1 || die "dkms add 失败"
dkms build  -m facetimehd -v 0.7.0.1 || die "dkms build 失败——内核 $KVER 太新，见上方 gcc 报错"
dkms install -m facetimehd -v 0.7.0.1 --force || die "dkms install 失败"

log "4/5 加载驱动并设置开机自启"
modprobe -r bdc_pci 2>/dev/null || true
modprobe facetimehd || die "modprobe facetimehd 失败"
echo "facetimehd" > /etc/modules-load.d/facetimehd.conf
depmod -a

log "5/5 验证"
sleep 1
lsmod | grep -i facetimehd || warn "模块未出现在 lsmod 中"
ls -l /dev/video* || warn "未生成 /dev/video* 设备节点"
log "完成。测试: v4l2-ctl --list-devices"

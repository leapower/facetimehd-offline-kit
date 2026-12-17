#!/usr/bin/env bash
# Broadcom 1570 (FaceTime HD) 摄像头驱动安装脚本
# 适用机型: MacBookPro12,1 / Ubuntu 26.04 / 内核 7.0.0-30-generic
# 用法: sudo bash install-facetimehd.sh
#
# 说明: 本脚本会安装内核模块和固件，需要 root 权限与可访问 GitHub 的网络。
#       脚本来源基于上游 patjak/bcwc_pcie 与 patjak/facetimehd-firmware 的文档步骤。

set -uo pipefail

log()  { printf '\n[facetimehd] %s\n' "$*"; }
warn() { printf '\n[警告] %s\n' "$*" >&2; }
die()  { printf '\n[错误] %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "需要 root 权限，请用 sudo 运行本脚本。"

KVER=$(uname -r)
WORKDIR=/usr/src/facetimehd-build
FIRMWARE_REPO=https://github.com/patjak/facetimehd-firmware.git
# 第一个是官方仓库；第二个包含较新内核（6.13+）的兼容性修复，作为编译失败时的备用
DRIVER_REPOS=(
  "https://github.com/patjak/bcwc_pcie.git"
  "https://github.com/jpa-rocha/facetimehd.git"
)

log "当前内核: $KVER"
lspci -nn -s 02:00.0 || true

log "1/5 安装编译依赖"
apt-get update || warn "apt-get update 失败，继续尝试安装"
DEBIAN_FRONTEND=noninteractive apt-get install -y \
  build-essential dkms git curl xz-utils cpio kmod "linux-headers-$KVER" \
  || die "依赖安装失败，请检查 apt 源与网络"

log "2/5 生成并安装摄像头固件"
mkdir -p "$WORKDIR"
cd "$WORKDIR"
[ -d facetimehd-firmware ] || git clone "$FIRMWARE_REPO" || die "固件仓库克隆失败"
cd facetimehd-firmware
make || die "固件生成失败（通常是下载 Apple 驱动包失败）"
make install || die "固件安装失败"
ls -l /lib/firmware/facetimehd/ 2>/dev/null \
  || ls -l /usr/lib/firmware/facetimehd/ 2>/dev/null \
  || warn "未找到固件目录，请检查 make install 的输出"

install_driver() {
  local repo="$1" name version src
  rm -rf "$WORKDIR/driver"
  git clone "$repo" "$WORKDIR/driver" || return 1
  cd "$WORKDIR/driver" || return 1
  name=$(grep -m1 '^PACKAGE_NAME=' dkms.conf | cut -d= -f2 | tr -d '"')
  version=$(grep -m1 '^PACKAGE_VERSION=' dkms.conf | cut -d= -f2 | tr -d '"')
  [ -n "$name" ] && [ -n "$version" ] || return 1
  src="/usr/src/${name}-${version}"
  rm -rf "$src"
  mkdir -p "$src"
  cp -a . "$src/"
  dkms add -m "$name" -v "$version" || return 1
  if ! dkms build -m "$name" -v "$version"; then
    dkms remove -m "$name" -v "$version" --all >/dev/null 2>&1
    return 1
  fi
  dkms install -m "$name" -v "$version" --force || return 1
  MODNAME=$name
  return 0
}

log "3/5 编译并安装驱动（DKMS，内核升级后会自动重编）"
ok=0
for repo in "${DRIVER_REPOS[@]}"; do
  log "尝试源码仓库: $repo"
  if install_driver "$repo"; then ok=1; break; fi
  warn "该源码编译失败，尝试下一个仓库"
done
[ "$ok" -eq 1 ] || die "所有驱动源码均编译失败，请查看上方 dkms/gcc 错误日志"

log "4/5 加载驱动并设置开机自启"
modprobe -r bdc_pci 2>/dev/null || true
modprobe "$MODNAME" || die "modprobe $MODNAME 失败"
echo "$MODNAME" > /etc/modules-load.d/facetimehd.conf

log "5/5 验证"
sleep 1
lsmod | grep -i facetimehd || warn "模块未出现在 lsmod 中"
ls -l /dev/video* || warn "未生成 /dev/video* 设备节点"
log "完成。可用 cheese 或 v4l2-ctl --list-devices 测试摄像头。"

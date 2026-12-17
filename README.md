# FaceTime HD 摄像头离线恢复工具包

用于 **MacBookPro12,1（2015 款）/ Ubuntu 26.04** 上 Broadcom 720p FaceTime HD 摄像头（PCI `14e4:1570`）的一键恢复。

重装系统后无需访问 GitHub、无需重新提取固件，一条命令即可让摄像头恢复工作。

## 原理

- `payload/facetimehd-payload.tar.gz` 内含：
  - 摄像头固件（`firmware.bin` + 传感器校准 `.dat` 文件）
  - `facetimehd` 驱动源码（DKMS 版本 `0.7.0.1`）
- `restore.sh` 会把它们还原到系统目录，然后用 **DKMS 针对当前内核重新编译**——因此重装后即使内核版本变化也能适配。
- 只需 apt 源可用（用于装 `build-essential`、`dkms`、`linux-headers`），**不依赖 GitHub**。

## 恢复步骤

在有网络的重装系统上：

```bash
git clone https://gitee.com/leapower/facetimehd-offline-kit.git
cd facetimehd-offline-kit
sudo bash restore.sh
```

脚本会自动完成：

1. 校验备份包完整性（SHA256）
2. 安装编译依赖（build-essential / dkms / kmod / 当前内核头文件）
3. 从离线包还原固件与驱动源码
4. DKMS 编译并安装驱动
5. 加载模块、设置开机自启、验证 `/dev/video0`

看到 `ls -l /dev/video*` 输出设备节点即成功。

## 验证摄像头

```bash
v4l2-ctl --list-devices                                  # 列出设备
v4l2-ctl -d /dev/video0 --list-formats-ext               # 查看支持的分辨率/格式
sudo apt install -y ffmpeg
ffmpeg -f v4l2 -video_size 1280x720 -i /dev/video0 -frames:v 1 /tmp/cam.jpg -y   # 抓一帧
```

打开 `/tmp/cam.jpg` 能看到画面即完全正常。图形界面预览可装 `cheese`。

## 常见问题

**Q: `v4l2-ctl` 报 `Permission denied`？**
把用户加入 `video` 组后重新登录：

```bash
sudo usermod -aG video $USER
```

**Q: `dkms build` 失败？**
通常是重装后的内核太新，源码里的 API 已变化。此时改从网络安装（会自动尝试带新内核修复的备用源码）：

```bash
# 原联网安装脚本（需能访问 GitHub）
sudo bash install-facetimehd.sh
```

**Q: 日志里出现 `taints kernel` / `signature and/or required key missing`？**
这是第三方 DKMS 模块的正常现象，无害，不影响使用。

**Q: 画面偏色 / 倒置？**
传感器校准文件（`.dat`）未匹配。查看日志确认加载了正确的 set file：

```bash
journalctl -k --no-pager | grep -i facetimehd | grep 'set file'
```

本包已验证加载 `1871_01XX.dat`，画面正常。

## 备份包校验值

`payload/facetimehd-payload.tar.gz` 的 SHA256：

```
60909a7484cf31aefb36f6700f42b5507d1ec919de3a59f09027da095ce39565
```

`restore.sh` 会自动校验；手动校验：`sha256sum payload/facetimehd-payload.tar.gz`。

## 备注

- 驱动版本：`facetimehd 0.7.0.1`
- 上游项目：`patjak/facetimehd`（原 `bcwc_pcie`）
- 本工具包在 MacBookPro12,1 / Ubuntu 26.04 / 内核 `7.0.0-30-generic` 上实测通过。

# FaceTime HD 摄像头驱动恢复工具包

让 **MacBook Pro 2015（MacBookPro12,1）** 上的 Broadcom 720p FaceTime HD 摄像头（PCI `14e4:1570`）在 Linux 下正常工作的完整方案。

适用于 Ubuntu 26.04，其他发行版原理相同。驱动以 DKMS 方式安装，内核升级后会自动重新编译。

---

## 目录结构

```
facetimehd-offline-kit/
├── README.md                          本说明文档
├── restore.sh                         离线一键恢复脚本（推荐，无需 GitHub）
├── install-facetimehd.sh              联网安装脚本（需能访问 GitHub，适合新内核）
├── push-to-github.sh                  一键同步本仓库到 GitHub（建公开仓库 + 推送）
└── payload/
    └── facetimehd-payload.tar.gz      固件 + 驱动源码备份（784 KB）
```

---

## 快速开始（重装系统后）

**推荐用离线脚本**——固件和源码都在包里，不依赖 GitHub：

```bash
git clone https://gitee.com/leapower/facetimehd-offline-kit.git
cd facetimehd-offline-kit
sudo bash restore.sh
```

看到 `ls -l /dev/video*` 输出设备节点即成功。

> 克隆私有仓库时需 Gitee 登录。若仓库已公开则无需登录。

---

## 两种安装方式怎么选

| 方式 | 脚本 | 适用情况 | 是否联网 |
|---|---|---|---|
| **离线恢复**（推荐） | `restore.sh` | 重装后恢复、GitHub 连不上、想要最省事 | 仅需 apt 源 |
| 联网安装 | `install-facetimehd.sh` | 内核很新、离线源码编译失败、想拉最新版 | 需 apt 源 + GitHub |

离线脚本内置的是实测通过的 `facetimehd 0.7.0.1`；联网脚本会自动尝试官方仓库和带新内核修复的备用仓库。

---

## 方案一：离线恢复（restore.sh）

脚本自动完成：

1. 校验备份包 SHA256
2. 安装编译依赖（build-essential / dkms / kmod / 当前内核头文件）
3. 从离线包还原固件与驱动源码到系统目录
4. DKMS 针对当前内核编译并安装驱动
5. 加载模块、设置开机自启、验证 `/dev/video0`

```bash
sudo bash restore.sh
```

---

## 方案二：联网安装（install-facetimehd.sh）

从 GitHub 拉取最新源码和固件，适合离线源码不兼容新内核的情况：

```bash
sudo bash install-facetimehd.sh
```

脚本会依次尝试两个源码仓库（官方 `patjak/bcwc_pcie`、含新内核修复的 `jpa-rocha/facetimehd`），固件仍从 `patjak/facetimehd-firmware` 生成。**需要能访问 GitHub**；如果网络不通请改用方案一。

---

## 验证摄像头

```bash
v4l2-ctl --list-devices                                   # 列出设备
v4l2-ctl -d /dev/video0 --list-formats-ext                # 查看支持的分辨率/格式

# 抓一帧图片确认能出画面
sudo apt install -y ffmpeg
ffmpeg -f v4l2 -video_size 1280x720 -i /dev/video0 -frames:v 1 /tmp/cam.jpg -y
```

打开 `/tmp/cam.jpg` 能看到画面即完全正常。图形界面实时预览可安装 `cheese`。

---

## 常见问题

**Q：`v4l2-ctl` 报 `Permission denied`？**
把用户加入 `video` 组后重新登录或重启：

```bash
sudo usermod -aG video $USER
```

**Q：`dkms build` 失败？**
重装后的内核太新，内置源码的 API 已变化。改用联网安装脚本拉带修复的源码：

```bash
sudo bash install-facetimehd.sh
```

**Q：日志里出现 `taints kernel` / `signature and/or required key missing`？**
第三方 DKMS 模块的正常现象，无害，不影响使用。

**Q：画面偏色 / 倒置？**
传感器校准文件（`.dat`）未匹配。查看日志确认加载了正确的 set file：

```bash
journalctl -k --no-pager | grep -i facetimehd | grep 'set file'
```

本包实测加载 `1871_01XX.dat`，画面正常。

**Q：没有 `/dev/video0` 但模块已加载？**
触发 udev 重新生成设备节点，或重启一次：

```bash
sudo udevadm trigger --subsystem-match=video4linux
```

---

## 备份包校验值

`payload/facetimehd-payload.tar.gz` 的 SHA256：

```
60909a7484cf31aefb36f6700f42b5507d1ec919de3a59f09027da095ce39565
```

`restore.sh` 会自动校验；手动校验：

```bash
sha256sum payload/facetimehd-payload.tar.gz
```

---

## 同步到 GitHub（可选）

本仓库托管在 Gitee。若要再同步一份到 GitHub 并公开，在网络可访问 github.com 的机器上：

```bash
GITHUB_TOKEN=ghp_xxx bash push-to-github.sh <你的GitHub用户名>
```

脚本会自动建公开仓库、推送、匿名验证。Token 需要 `repo` 权限，可在 https://github.com/settings/tokens 生成；用后建议撤销。

> 注意：`push-to-github.sh` 需要能访问 **github.com** 主域名（git push 走这里），仅 api/raw 子域通是不够的。

---

## 背景与致谢

- 驱动版本：`facetimehd 0.7.0.1`（上游项目 [patjak/facetimehd](https://github.com/patjak/facetimehd)，原 `bcwc_pcie`）
- 固件来源：[patjak/facetimehd-firmware](https://github.com/patjak/facetimehd-firmware)
- 本方案在 MacBookPro12,1 / Ubuntu 26.04 / 内核 `7.0.0-30-generic` 上实测通过，摄像头可正常出图。

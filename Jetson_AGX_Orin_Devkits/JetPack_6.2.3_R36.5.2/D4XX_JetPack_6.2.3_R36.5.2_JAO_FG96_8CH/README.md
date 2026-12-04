# FG96-8CH + D4xx 固件升级包（JetPack 6.2.3 / L4T R36.5.2）

适用：AGX Orin + FG96-8CH，内核 `5.15.199-tegra`。

## 内容

| 路径 | 说明 |
|---|---|
| `rootfs/boot/tegra234-p3737-camera-4xd4xx-fg96-8ch-overlay.dtbo` | 4×D457 overlay |
| `rootfs/boot/tegra234-p3737-camera-8xd4xx-fg96-8ch-overlay.dtbo` | 8×D457 overlay |
| `rootfs/lib/modules/.../i2c/d4xx.ko` | D4xx 驱动（含 -121 自动恢复 + 限流日志，1.0.1.26） |
| `rootfs/lib/modules/.../i2c/max9295.ko` `max9296.ko` | GMSL2 ser/deser（多串行器 + pipe API） |
| `rootfs/lib/modules/.../i2c/fzcam.ko` | 厂商相机配置驱动 |
| `rootfs/lib/modules/.../camera/tegra-camera.ko` | VI 驱动（含 D4XX metadata 节点） |
| `rootfs/lib/modules/.../v4l2-core/videodev.ko` | fourcc 描述补丁 |
| `rootfs/lib/modules/.../rtcpu/capture-ivc.ko` `nvcsi/nvhost-nvcsi-t194.ko` | 视频栈配套 |

## 安装

```bash
tar xzf fg96_8ch_d4xx_jp6.2.3_*.tar.gz
cd fg96_8ch_d4xx_jp6.2.3
sudo ./install.sh                 # 默认 4x overlay
# sudo ./install.sh --overlay=8x
# sudo ./install.sh --overlay=none   # 只装驱动，不改启动项
sudo reboot
```

回退：脚本会把被替换文件备份到 `/var/backups/fg96-d4xx-<时间戳>/`，`cp -a` 回去再 reboot。

## 验证

```bash
v4l2-ctl --list-devices            # 每台相机 7 个节点（Depth/Color/IR/IMU + 3 metadata）
cd ~/fg96_8ch_d4xx/tools && ./v4l2_multi 10 \
  /dev/video0:z16:1280x720 /dev/video7:z16:1280x720
sudo LD_LIBRARY_PATH=/usr/local/lib ./rs_stream_multi 10
```

## 已知说明

- 每次开流丢首帧（`corr_err err_data 131072`）属正常，应用忽略第一帧；
- D401（CAM2）只有 depth 可用，IMU 启流会失败（无硬件）；
- 不要用多个 `v4l2-ctl` 进程分别开流，先设格式再一起 STREAMON；
- d4xx i2c 连续 8 次失败会自动重建 serdes i2c 通路（`serdes i2c path recovered`）；
  调试可 `echo 1 > /sys/module/d4xx/parameters/force_recover` 手动触发一次。

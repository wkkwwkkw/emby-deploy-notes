# 硬件转码配置

## 为什么要开硬解

软件转码（CPU 解码+编码）的力量：

| 场景 | 软解 CPU 占用 | 硬解 CPU 占用 |
|---|---|---|
| 1080p → 720p 单路 | 60-80% | 5-10% |
| 4K → 1080p 单路 | 打满，卡顿 | 15-25% |
| 多路并发 | 基本不可能 | 每路 +5% |

结论：**只要有核显，一定要开**。

## Intel 核显（最省事）

支持 QuickSync 的核显从 6 代（Skylake）开始比较可用，8 代以后（UHD 630）体验明显更好。

```yaml
services:
  emby:
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "107"
```

容器里验证：

```bash
docker exec emby ls -l /dev/dri/
# 应该看到 card0 和 renderD128
```

Emby 后台设置：

```
设置 → 转码 → 启用硬件加速
  → 硬件加速类型: Intel QuickSync (QSV)
  → 勾选: 启用硬件解码
  → 勾选: 启用硬件编码
```

**验证是否真的用上了**：播放一个需要转码的视频，然后

```bash
# Intel 核显占用
sudo intel_gpu_top
```

能看到 Video/VideoEnhance 引擎有占用，说明硬解生效。

## AMD 核显

```yaml
devices:
  - /dev/dri:/dev/dri
```

Emby 里选 **VAAPI**，设备路径填 `/dev/dri/renderD128`。

## NVIDIA 独显

不走 `/dev/dri`，需要 nvidia-container-toolkit：

```bash
# 宿主机装
distribution=$(. /etc/os-release; echo $ID$VERSION_ID)
curl -s -L https://nvidia.github.io/libnvidia-container/gpgkey | sudo apt-key add -
curl -s -L https://nvidia.github.io/libnvidia-container/$distribution/libnvidia-container.list | \
  sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list
sudo apt update && sudo apt install -y nvidia-container-toolkit
```

compose：

```yaml
services:
  emby:
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: 1
              capabilities: [gpu]
```

Emby 里选 **NVENC**。

## 常见失败原因

| 现象 | 原因 | 解决 |
|---|---|---|
| 日志 `Failed to open /dev/dri/renderD128` | 容器没映射设备 | compose 加 `devices` |
| 设备存在但打不开 | 权限不够 | 加 `group_add` |
| 开了硬解但 CPU 还是高 | 格式不支持硬解 | 检查编码格式（见下表） |
| 转码后花屏 | 驱动 bug | 升级内核或换 old 驱动 |

## 硬解支持的格式（Intel 8 代以后）

| 编码 | 解码 | 编码 |
|---|---|---|
| H.264 | ✅ | ✅ |
| HEVC/H.265 8bit | ✅ | ✅ |
| HEVC 10bit | ✅ | ✅ |
| VP9 | ✅ | ❌ |
| AV1 | 11 代以后 | 11 代以后 |

**注意**：HDR 转 SDR 的色调映射（Tone Mapping）需要额外配置，Emby 自带的实现效果一般，要求高的话建议客户端直接解 HDR。

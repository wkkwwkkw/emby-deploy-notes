# Docker 部署 Emby 的 5 个坑

家里 NAS 跑了三年 Emby，前前后后重装过十几次。这篇把 Docker 部署里最容易踩的坑整理一下。

## 一、device 映射别漏 /dev/dri

想让 Emby 走硬件转码，容器里必须映射显卡设备：

```yaml
devices:
  - /dev/dri:/dev/dri
```

光映射还不够，容器里的用户要能读写 `/dev/dri/renderD128`，否则日志里会一直报：

```
Failed to open /dev/dri/renderD128
```

解决办法是把容器用户加入 `render` 组，或者直接在 compose 里写：

```yaml
group_add:
  - "107"   # 宿主机 render 组 GID，用 getent group render 查
```

## 二、DOTNET_GCHeapHardLimit 治标不治本

网上很多人说加这个环境变量能限制 Emby 内存：

```yaml
environment:
  - DOTNET_GCHeapHardLimit=0xC0000000  # 3GB
```

实测只对**托管堆**有效，非托管部分照涨。8G 内存的机器跑 Emby 基本不够，稳定在 3.5G 以上是常态。

我在 8G 的机器上观察了一周，`free -m` 的 available 长期在 800M 上下，一旦有转码任务就容易触发 OOM。

**结论**：这个参数能延缓，但不能根治。要多开就上 16G。

## 三、strm 文件的路径映射要一致

用 strm 直链方案的话，容器内外的路径必须对得上。

常见错误：
- 宿主机挂 `/mnt/media`
- 容器里挂 `/media`
- strm 文件里写的是 `/mnt/media/xxx.strm`

结果 Emby 扫出来一堆无效路径，播放全部失败。

**建议**：宿主机和容器用同一个路径，少一层映射少一堆问题。

## 四、转码缓存别放系统盘

默认转码缓存会在容器的工作目录，也就是镜像层里。转码一多，磁盘直接爆。

单独挂一块：

```yaml
volumes:
  - /mnt/ssd/emby-transcode:/transcode
```

然后 Emby 设置里：`转码 → 转码临时目录` 指到 `/transcode`。

用 SSD 效果更好，机械盘会拖慢起播速度。

## 五、扫描触发别太勤

新版 Emby 的实时监控（Real-time monitoring）在文件多的时候会把 CPU 吃满，尤其配合 strm 方案——因为每个 strm 都要去读一次远端。

**建议**：关掉实时监控，改用定时任务或 API 触发：

```bash
# 手动触发全库扫描
TOKEN="你的api key"
curl -X POST "http://localhost:8096/emby/Library/Refresh?api_key=$TOKEN"
```

比在界面里点稳定，也方便写进 crontab。

## 小结

前两个坑最要命：
- 硬件转码不通 → CPU 直接跑满，功耗上去，多路播放必卡
- 内存不够 → 周期性被 OOM 杀掉重启，客户端莫名断线

有个自检脚本可以一条命令查清第一个问题：[check-hw-transcode.sh](../scripts/check-hw-transcode.sh)

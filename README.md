# Emby 部署笔记

自己在家里 NAS 上跑 Emby 三年的踩坑记录，整理成可复用的文档和脚本。

## 这是什么

不是教程站，是**实际部署时遇到问题、解决完记下来的东西**。

- [Docker 部署的 5 个坑](docs/docker-setup.md)
- [硬件转码配置](docs/transcoding.md)
- [常见问题排查](docs/troubleshooting.md)
- [自检脚本](scripts/check-hw-transcode.sh) — 一条命令查清硬件转码到底通不通

## 自检脚本

```bash
curl -O https://raw.githubusercontent.com/wkkwwkkw/emby-deploy-notes/main/scripts/check-hw-transcode.sh
bash check-hw-transcode.sh emby
```

会依次检查：宿主机渲染设备 → 权限 → 内核驱动 → 容器映射 → 容器内可读写 → 日志错误。

## 快速部署

```yaml
services:
  emby:
    image: emby/embyserver:4.9.3.0
    container_name: emby
    network_mode: host
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "107"
    volumes:
      - ./config:/config
      - ./media:/media
      - /mnt/ssd/transcode:/transcode
    environment:
      - UID=1000
      - GID=1000
      - TZ=Asia/Shanghai
    restart: unless-stopped
```

`group_add` 里的数字是宿主机 `render` 组的 GID，用 `getent group render` 查。

## 关于

这些笔记来自实际运维经验。如果你也在折腾家里的影音库，可以看看 [4K520](https://www.4k520.cn) —— 我把这几年积累的片源和播放方案整理在那里。

## License

MIT

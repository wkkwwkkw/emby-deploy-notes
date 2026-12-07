# 常见问题排查

## 播放卡顿

先分清是**网络问题**还是**转码问题**：

1. 播放时看 Emby 后台 → 控制台 → 正在播放
2. 如果显示「转码」，看是视频转码还是音频转码
3. 如果显示「直接播放」，那就是网络问题

**网络问题的判断**：

```bash
# 从客户端所在网络测速
curl -o /dev/null -w "%{speed_download}\n" "http://服务器:8096/emby/Items/xxx/Download?api_key=xxx"
```

低于 10 MB/s 就可能是瓶颈。

## 扫描不到新文件

按顺序排查：

1. **文件名**：Emby 靠文件名匹配元数据，命名混乱就扫不出来
   - 剧集：`剧名 (年份)/Season 1/剧名 S01E01.mkv`
   - 电影：`电影名 (年份)/电影名 (年份).mkv`
2. **权限**：容器用户要能读
   ```bash
   docker exec emby ls -l /media/你的目录
   ```
3. **strm 路径**：见 [docker-setup.md](docker-setup.md) 第三条
4. **触发扫描**：
   ```bash
   curl -X POST "http://localhost:8096/emby/Library/Refresh?api_key=你的key"
   ```

## 内存一直涨

Emby 用 .NET 运行时，内存会缓慢累积，这是正常现象。异常情况：

```bash
# 看容器内存
docker stats emby --no-stream
```

如果超过物理内存 60% 且持续上涨，考虑：

1. 定时重启（不推荐，会断线）
2. 加内存（推荐）
3. 检查是否有异常转码任务

`DOTNET_GCHeapHardLimit` 只能限制托管堆，非托管堆不受控。

## 封面刮不出来

Emby 自带刮削器对国产剧和综艺支持一般。

**推荐流程**：

1. 用 [TinyMediaManager](https://www.tinymediamanager.org/) 在本地刮好
2. 生成 `.nfo` 文件放在视频同目录
3. Emby 设置 → 媒体库 → 取消勾选所有在线刮削器，只保留「本地元数据」

这样完全可控，不会被错误的匹配覆盖。

## 客户端连不上服务器

| 症状 | 原因 | 排查 |
|---|---|---|
| 手机能连，电视连不上 | 电视 DNS 缓存了旧 IP | 重启电视或改用 223.5.5.5 |
| 局域网能连，外网不行 | 端口没映射 / 公网 IP 变了 | 检查路由器端口转发 |
| 连上但很慢 | 跨运营商 | 换个端口/线路 |
| 提示「无法连接」但 ping 通 | 代理干扰 | 播放器里关掉代理 |

## 日志位置

```bash
# 实时看
docker logs -f emby --tail 100

# 只看错误
docker logs emby 2>&1 | grep -iE "error|fail|warn" | tail -50

# 找转码相关
docker logs emby 2>&1 | grep -iE "transcod|dev/dri|vaapi|qsv"
```

## API 常用命令

```bash
# 换 token
TOKEN="你的api key"
BASE="http://localhost:8096"

# 触发全库扫描
curl -X POST "$BASE/emby/Library/Refresh?api_key=$TOKEN"

# 列出媒体库
curl "$BASE/emby/Library/VirtualFolders?api_key=$TOKEN"

# 列出正在播放
curl "$BASE/emby/Sessions?api_key=$TOKEN" | python3 -m json.tool

# 重启服务
curl -X POST "$BASE/emby/System/Restart?api_key=$TOKEN"
```

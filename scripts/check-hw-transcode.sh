#!/bin/bash
# Emby 硬件转码自检脚本
# 用法: bash check-hw-transcode.sh [容器名]
# 检查宿主机和容器里的 /dev/dri 是否可用

set -u
CONTAINER="${1:-emby}"

echo "=== Emby 硬件转码自检 ==="
echo

# 1. 宿主机是否有核显
echo "[1/6] 检查宿主机渲染设备"
if [ -e /dev/dri/renderD128 ]; then
    echo "  OK: /dev/dri/renderD128 存在"
else
    echo "  FAIL: 找不到 /dev/dri/renderD128"
    echo "  原因: 宿主机没有核显，或核显被禁用"
    echo "  排查: lspci | grep -i vga"
    exit 1
fi

# 2. 权限
echo
echo "[2/6] 检查渲染设备权限"
PERM=$(stat -c "%a %U:%G" /dev/dri/renderD128 2>/dev/null)
echo "  权限: $PERM"
RENDER_GID=$(getent group render | cut -d: -f3)
if [ -n "$RENDER_GID" ]; then
    echo "  render 组 GID: $RENDER_GID (compose 里需要 group_add: [$RENDER_GID])"
else
    echo "  WARN: 系统里没有 render 组"
fi

# 3. 内核驱动
echo
echo "[3/6] 检查内核驱动"
if ls /sys/module/i915 >/dev/null 2>&1; then
    echo "  OK: i915 (Intel) 已加载"
elif ls /sys/module/amdgpu >/dev/null 2>&1; then
    echo "  OK: amdgpu (AMD) 已加载"
elif ls /sys/module/nvidia >/dev/null 2>&1; then
    echo "  OK: nvidia 已加载（需要 nvidia-container-toolkit，不走 /dev/dri）"
else
    echo "  WARN: 没检测到已知显卡驱动模块"
fi

# 4. 容器是否映射了设备
echo
echo "[4/6] 检查容器设备映射"
if command -v docker >/dev/null 2>&1; then
    if docker ps --format '{{.Names}}' | grep -qx "$CONTAINER"; then
        DEVS=$(docker inspect "$CONTAINER" --format '{{range .HostConfig.Devices}}{{.PathOnHost}} {{end}}')
        if echo "$DEVS" | grep -q "dri"; then
            echo "  OK: 容器映射了 $DEVS"
        else
            echo "  FAIL: 容器没有映射 /dev/dri"
            echo "  compose 里加: devices: [\"/dev/dri:/dev/dri\"]"
        fi
    else
        echo "  SKIP: 找不到容器 $CONTAINER（用法: $0 <容器名>）"
    fi
else
    echo "  SKIP: 没有 docker 命令"
fi

# 5. 容器内能否打开设备
echo
echo "[5/6] 检查容器内设备可读"
if docker ps --format '{{.Names}}' | grep -qx "$CONTAINER" 2>/dev/null; then
    if docker exec "$CONTAINER" sh -c 'test -e /dev/dri/renderD128' 2>/dev/null; then
        if docker exec "$CONTAINER" sh -c 'test -r /dev/dri/renderD128 && test -w /dev/dri/renderD128' 2>/dev/null; then
            echo "  OK: 容器内可读写"
        else
            echo "  FAIL: 容器内存在但不可读写 → 加 group_add"
        fi
    else
        echo "  FAIL: 容器内看不到 /dev/dri/renderD128"
    fi
else
    echo "  SKIP"
fi

# 6. Emby 日志里的转码错误
echo
echo "[6/6] 最近的 Emby 转码错误"
if docker ps --format '{{.Names}}' | grep -qx "$CONTAINER" 2>/dev/null; then
    ERRS=$(docker logs --tail 500 "$CONTAINER" 2>&1 | grep -iE "dev/dri|renderD128|vaapi|qsv|transcod" | tail -5)
    if [ -n "$ERRS" ]; then
        echo "$ERRS" | sed 's/^/  /'
    else
        echo "  日志里没有相关错误"
    fi
else
    echo "  SKIP"
fi

echo
echo "=== 完成 ==="
echo "如果 1-5 全 OK 但转码还是不通，去 Emby 后台确认："
echo "  设置 → 转码 → 启用硬件加速（选 Intel QuickSync 或 VAAPI）"

#!/bin/bash
set -e

log() { echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"; }

cleanup() {
    kill -TERM $(jobs -p) 2>/dev/null || true
    wait 2>/dev/null || true
}
trap cleanup EXIT
trap 'log "收到退出信号, 正在停止服务..."; exit 0' SIGTERM SIGINT
log "构建版本: $(cat /VERSION 2>/dev/null || echo unknown)"
WARP_VER="$(dpkg-query -W -f='${Version}\n' cloudflare-warp 2>/dev/null | sed 's/-.*$//' || true)"
[ -z "$WARP_VER" ] && WARP_VER="unknown"
log "WARP 版本: ${WARP_VER}"

valid_port() {
    [[ $1 =~ ^[1-9][0-9]{0,4}$ ]] && (( $1 <= 65535 ))
}

if ! valid_port "$SOCKS5_PROXY_PORT" || ! valid_port "$HTTP_PROXY_PORT" || [[ $SOCKS5_PROXY_PORT = "$HTTP_PROXY_PORT" ]]; then
    log "SOCKS5_PROXY_PORT 和 HTTP_PROXY_PORT 必须是不同的有效端口"
    exit 2
fi

warp-svc > /dev/null 2>&1 &
WARP_SVC_PID=$!

wait_for_registration() {
    local expected=$1 attempt
    ACCOUNT_TYPE=""
    for attempt in {1..30}; do
        kill -0 "$WARP_SVC_PID" 2>/dev/null || break
        if WARP_STATUS=$(LC_ALL=C warp-cli --accept-tos registration show 2>&1); then
            ACCOUNT_TYPE=$(sed -n 's/[[:space:]]*$//; s/^[[:blank:]]*Account type:[[:blank:]]*//p' <<<"$WARP_STATUS")
            [ -z "$ACCOUNT_TYPE" ] || return 0
        fi

        # 只有客户端明确报告缺少注册记录时才允许创建身份.
        if [ "$expected" = "allow-missing" ] && grep -Eq '^Error: Missing registration(\.( Try running: .*)?)?$' <<<"$WARP_STATUS"; then
            return 0
        fi
        sleep 1
    done
    log "无法确认 WARP 注册状态, 启动失败"
    return 4
}

wait_for_registration allow-missing
requested_license=$WARP_LICENSE_KEY
if [ -z "$ACCOUNT_TYPE" ]; then
    if [ -n "$WARP_TOKEN_URL" ]; then
        log "Team 注册"
        requested_license=""
        warp-cli --accept-tos registration token "$WARP_TOKEN_URL" 1>/dev/null
    else
        log "注册 WARP 账户"
        warp-cli --accept-tos registration new 1>/dev/null
    fi
    wait_for_registration registered
fi
log "WARP 账户类型: $ACCOUNT_TYPE"
if [ -n "$requested_license" ] && [ "$ACCOUNT_TYPE" != "Team" ]; then
    CUR_LICENSE=$(sed -n 's/[[:space:]]*$//; s/^[[:blank:]]*License:[[:blank:]]*//p' <<<"$WARP_STATUS")
    if [ "$CUR_LICENSE" != "$requested_license" ]; then
        log "正在绑定新 License"
        warp-cli --accept-tos registration license "$requested_license" 1>/dev/null
    fi
fi

log "WARP 等待连接建立..."
warp-cli --accept-tos connect 1>/dev/null
for i in {1..15}; do
    if LC_ALL=C warp-cli --accept-tos status | grep -q "Status update: Connected"; then
        break
    fi
    sleep 1
    if [ "$i" -eq 15 ]; then
        log "WARP 连接超时, 启动失败"
        exit 5
    fi
done
log "WARP 连接成功"

log "启动 3proxy, SOCKS5: ${SOCKS5_PROXY_PORT}, HTTP: ${HTTP_PROXY_PORT}"
3proxy /dev/stdin <<EOF &
auth iponly
allow * * * * CONNECT,BIND
socks -46 -i0.0.0.0 -p${SOCKS5_PROXY_PORT} -DeCloudflareWARP
flush
proxy -46 -i0.0.0.0 -p${HTTP_PROXY_PORT} -DeCloudflareWARP
EOF
wait -n

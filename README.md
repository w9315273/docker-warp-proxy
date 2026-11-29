# Docker WARP Proxy

容器使用官方 Cloudflare WARP 客户端建立隧道，3proxy 提供 SOCKS5（默认 `1080`）和 HTTP（默认 `3128`，支持 HTTPS CONNECT）代理。两个入口只转发 TCP 连接，均通过 `CloudflareWARP` 接口出站。

支持免费账户、License 和 Zero Trust。升级时请继续挂载原来的注册目录。启动脚本会复用已有身份，仅在 WARP 明确报告缺少注册记录时创建账户。查询持续失败时，容器会退出并保留注册数据。

## ZeroTrust `TOKEN_URL` 获取方法
首先需要有 ZeroTrust 账号, 自行免费开通.<br>
浏览器最好使用无痕窗口转到以下地址, 进行账号登陆.
```
https://<你的ZeroTrust组织名>.cloudflareaccess.com/warp
```
登陆完成后, 有个 `Open Cloudflare WARP` 的蓝色按钮, 右键检查元素.<br>
把两个单引号‘ ’之间的
```
com.cloudflare.warp://超级长的一串字符复制下来
```
这就是 `TOKEN_URL`<br>
⚠️ `TOKEN_URL` 有时限, 尽快运行容器完成绑定. ⚠️
<br><br>

## docker compose

```bash
docker compose up -d
```

## 测试

```bash
curl -fsS --socks5-hostname 127.0.0.1:1080 https://www.cloudflare.com/cdn-cgi/trace | grep '^warp='
curl -fsS --proxy http://127.0.0.1:3128 https://www.cloudflare.com/cdn-cgi/trace | grep '^warp='
```

`warp=on` 或 `warp=plus` 表示请求经过 WARP。

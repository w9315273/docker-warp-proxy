FROM ubuntu:26.04

ARG PROJECT_VERSION=2.0.0
ARG THREEPROXY_VERSION=1.0.4-261121090854
ARG WARP_VERSION

RUN apt-get update && \
    apt-get install -y --no-install-recommends curl ca-certificates && \
    curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg -o /usr/share/keyrings/cloudflare-warp.asc && \
    curl -fsSL https://3proxy.org/repo/3proxy-release-key.asc -o /usr/share/keyrings/3proxy.asc && \
    . /etc/os-release && \
    echo "deb [signed-by=/usr/share/keyrings/cloudflare-warp.asc] https://pkg.cloudflareclient.com/ ${VERSION_CODENAME} main" > /etc/apt/sources.list.d/cloudflare-client.list && \
    echo "deb [signed-by=/usr/share/keyrings/3proxy.asc] https://3proxy.org/repo/deb current main" > /etc/apt/sources.list.d/3proxy.list && \
    apt-get update && \
    apt-get install -y --no-install-recommends "3proxy=${THREEPROXY_VERSION}" "cloudflare-warp${WARP_VERSION:+=$WARP_VERSION}" && \
    apt-get purge -y --auto-remove curl && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

ENV SOCKS5_PROXY_PORT=1080
ENV HTTP_PROXY_PORT=3128

LABEL org.opencontainers.image.version="${PROJECT_VERSION}"
RUN printf '%s\n' "$PROJECT_VERSION" > /VERSION

COPY --chmod=755 start.sh /start.sh

ENTRYPOINT ["/start.sh"]

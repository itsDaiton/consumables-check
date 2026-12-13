# Local check environment: Lua 5.1, LuaRocks, the dev rockspec's tools, and StyLua.
# Build and run it with scripts/check.ps1.
FROM docker.io/library/alpine:3.22

RUN apk add --no-cache bash build-base curl git lua5.1 lua5.1-dev luarocks5.1 unzip \
    && ln -s /usr/bin/lua5.1 /usr/local/bin/lua \
    && ln -s /usr/bin/luarocks-5.1 /usr/local/bin/luarocks \
    && luarocks config variables.LUA_INCDIR /usr/include

ARG STYLUA_VERSION=2.6.0
RUN curl -fsSL -o /tmp/stylua.zip \
        "https://github.com/JohnnyMorganz/StyLua/releases/download/v${STYLUA_VERSION}/stylua-linux-x86_64-musl.zip" \
    && unzip -o /tmp/stylua.zip -d /usr/local/bin \
    && chmod +x /usr/local/bin/stylua \
    && rm /tmp/stylua.zip

COPY consumables-check-dev-1.rockspec /tmp/
RUN cd /tmp && luarocks test --prepare consumables-check-dev-1.rockspec

WORKDIR /src

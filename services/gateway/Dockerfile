FROM openresty/openresty:1.31-alpine@sha256:604c8c67ac5531f564c4ad282a8c3bb137c5a5ecb6caefb6e4354fae9d96b637
COPY nginx.conf /usr/local/openresty/nginx/conf/nginx.conf
COPY gateway.lua /usr/local/openresty/lualib/gateway.lua
USER 65532
EXPOSE 8080

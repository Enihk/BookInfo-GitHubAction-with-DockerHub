# syntax=docker/dockerfile:1
# Build context: repository root

FROM scratch

ADD --unpack=true https://dl-cdn.alpinelinux.org/alpine/v3.21/releases/x86_64/alpine-minirootfs-3.21.3-x86_64.tar.gz /

RUN apk add --no-cache nodejs npm ca-certificates

ARG service_version
ENV SERVICE_VERSION=${service_version:-v1}

WORKDIR /opt/microservices
COPY src/ratings/package.json ./
RUN npm install

COPY src/ratings/ratings.js ./

EXPOSE 9080
CMD ["node", "/opt/microservices/ratings.js", "9080"]
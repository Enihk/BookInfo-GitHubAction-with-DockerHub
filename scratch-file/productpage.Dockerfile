# syntax=docker/dockerfile:1
# Build context: repository root

FROM scratch

ADD --unpack=true https://dl-cdn.alpinelinux.org/alpine/v3.21/releases/x86_64/alpine-minirootfs-3.21.3-x86_64.tar.gz /

RUN apk add --no-cache python3 py3-pip python3-dev build-base libffi-dev openssl-dev

WORKDIR /opt/microservices

COPY src/productpage/requirements.txt ./
RUN pip install --no-cache-dir --break-system-packages -r requirements.txt

COPY src/productpage/productpage.py ./
COPY src/productpage/templates ./templates
COPY src/productpage/static ./static

ARG flood_factor
ENV FLOOD_FACTOR=${flood_factor:-0}

EXPOSE 9080
CMD ["gunicorn", "-b", "[::]:9080", "productpage:app", "-w", "8", "--keep-alive", "2", "-k", "gevent"]
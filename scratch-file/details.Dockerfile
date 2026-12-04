# syntax=docker/dockerfile:1

FROM scratch

# Download and unpack the minimal Alpine root filesystem (no other base image)
ADD --unpack=true https://dl-cdn.alpinelinux.org/alpine/v3.21/releases/x86_64/alpine-minirootfs-3.21.3-x86_64.tar.gz /

# Install Ruby and Bundler
RUN apk add --no-cache ruby ruby-bundler ruby-json ruby-etc

WORKDIR /opt/microservices
COPY src/details/Gemfile src/details/Gemfile.lock /opt/microservices/

# Build tools are installed temporarily for gems with native extensions, then removed
RUN apk add --no-cache --virtual .build-deps build-base ruby-dev \
 && bundle install \
 && apk del .build-deps

COPY src/details/details.rb /opt/microservices/

# Bind to 0.0.0.0 explicitly to avoid musl getaddrinfo issues
RUN sed -i "s/:BindAddress => '\*'/:BindAddress => '0.0.0.0'/" /opt/microservices/details.rb

ARG service_version
ENV SERVICE_VERSION=${service_version:-v1}
ARG enable_external_book_service
ENV ENABLE_EXTERNAL_BOOK_SERVICE=${enable_external_book_service:-false}

EXPOSE 9080

CMD ["ruby", "details.rb", "9080"]

USER 1000
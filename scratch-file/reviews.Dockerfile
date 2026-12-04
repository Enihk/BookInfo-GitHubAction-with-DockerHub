# syntax=docker/dockerfile:1

# ---------- Stage 1: build the app with Gradle (JDK 8) ----------
FROM scratch AS builder

ADD --unpack=true https://dl-cdn.alpinelinux.org/alpine/v3.21/releases/x86_64/alpine-minirootfs-3.21.3-x86_64.tar.gz /

# musl resolver config — required for Gradle to resolve Maven repos
RUN printf 'hosts: files dns\n' > /etc/nsswitch.conf

RUN apk add --no-cache openjdk8 bash curl unzip libstdc++ \
 && curl -fsSL -o /tmp/gradle.zip https://services.gradle.org/distributions/gradle-8.13-bin.zip \
 && unzip -q /tmp/gradle.zip -d /opt \
 && rm /tmp/gradle.zip

ENV JAVA_HOME=/usr/lib/jvm/java-1.8-openjdk
ENV PATH=/opt/gradle-8.13/bin:/usr/lib/jvm/java-1.8-openjdk/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
ENV GRADLE_OPTS="-Xmx512m -Dorg.gradle.daemon=false -Dorg.gradle.parallel=false"

WORKDIR /home/gradle
COPY src/reviews/ /home/gradle

RUN --mount=type=cache,target=/root/.gradle \
    gradle build -x test --no-daemon --console=plain

# ---------- Stage 2: runtime image (Open Liberty on Java 17) ----------
FROM scratch

ADD --unpack=true https://dl-cdn.alpinelinux.org/alpine/v3.21/releases/x86_64/alpine-minirootfs-3.21.3-x86_64.tar.gz /

RUN apk add --no-cache openjdk17-jre-headless bash \
 && apk add --no-cache --virtual .tmp curl unzip \
 && mkdir -p /opt/ol \
 && curl -fsSL -o /tmp/ol.zip https://repo1.maven.org/maven2/io/openliberty/openliberty-kernel/24.0.0.12/openliberty-kernel-24.0.0.12.zip \
 && unzip -q /tmp/ol.zip -d /opt/ol \
 && rm /tmp/ol.zip \
 && adduser -D -u 1001 -G root liberty \
 && apk del .tmp

ENV JAVA_HOME=/usr/lib/jvm/java-17-openjdk
ENV PATH=/opt/ol/wlp/bin:/usr/lib/jvm/java-17-openjdk/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
ENV SERVERDIRNAME=reviews

COPY --from=builder /home/gradle/reviews-wlpcfg/servers/LibertyProjectServer/ /opt/ol/wlp/usr/servers/defaultServer/

RUN /opt/ol/wlp/bin/featureUtility installServerFeatures --acceptLicense /opt/ol/wlp/usr/servers/defaultServer/server.xml --verbose \
 && mkdir -p /opt/ol/wlp/output \
 && chown -R 1001:0 /opt/ol/wlp \
 && chmod -R g=rwx /opt/ol/wlp/output /opt/ol/wlp/usr/servers

# musl resolver config
RUN printf 'hosts: files dns\n' > /etc/nsswitch.conf

USER 1001

ARG service_version
ARG enable_ratings
ARG star_color
ENV SERVICE_VERSION=${service_version:-v1}
ENV ENABLE_RATINGS=${enable_ratings:-false}
ENV STAR_COLOR=${star_color:-black}

EXPOSE 9080
CMD ["/opt/ol/wlp/bin/server", "run", "defaultServer"]
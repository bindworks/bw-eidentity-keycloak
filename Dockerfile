FROM debian:bookworm-slim AS providers

RUN apt-get update && apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  unzip \
  && rm -rf /var/lib/apt/lists/*

COPY build-keycloak-root /tmp/source/

RUN cd /tmp/source && ./build-keycloak-root


# Base pinned to upstream's numbered build tag, never the floating 26.8.3 tag.
# 26.8.3 fixes CVE-2026-112206 (unauthenticated heap exhaustion through pushed
# authorization requests) and 36 more, among them two account takeovers
# (CVE-2026-127227, CVE-2026-114461).
# 26.8.3-0 (quay.io/keycloak/keycloak@sha256:d4b6ba7b426d96b94d4b47d631d6eaa435c86a4857785491522aec92c51bc222)
# ships Red Hat OpenJDK 21.0.13.1, the build fixed for CVE-2026-114938
# (Java4Shell), as 26.8.2-3 did.
# Both FROM lines must stay on the same tag. After any base change, verify:
#   docker run --rm --entrypoint java <image> -version   # must be >= 21.0.13.1
FROM quay.io/keycloak/keycloak:26.8.3-0 AS builder

ENV KC_DB=postgres \
    KC_CACHE=ispn \
    KC_CACHE_STACK=jdbc-ping \
    KC_HEALTH_ENABLED=true \
    KC_METRICS_ENABLED=true \
    KC_FEATURES=persistent-user-sessions,organization,authorization

COPY --from=providers /tmp/source/keycloak-root/ /opt/keycloak/
COPY themes/ /opt/keycloak/themes/

RUN /opt/keycloak/bin/kc.sh build


FROM quay.io/keycloak/keycloak:26.8.3-0

ENV KEYCLOAK_DOCKER_REVISION=26.8.3-0-bw1

COPY --from=builder /opt/keycloak/ /opt/keycloak/

CMD ["start", "--optimized"]

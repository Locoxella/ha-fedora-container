FROM registry.fedoraproject.org/fedora:44@sha256:aba5a404af21d03be18af10a706d40aebfb16a3cc21694f65e1909352f473016

RUN dnf -y install bash ca-certificates curl findutils git-core jq less \
        nginx shadow-utils tar ttyd util-linux \
    && dnf clean all

COPY --chmod=0755 run.sh /usr/local/bin/fedora-shell
COPY ingress.conf /etc/nginx/fedora-shell.conf

ARG BUILD_VERSION
ARG BUILD_ARCH
LABEL io.hass.type="app" \
      io.hass.version="${BUILD_VERSION}" \
      io.hass.arch="${BUILD_ARCH}" \
      org.opencontainers.image.source="https://github.com/Locoxella/ha-fedora-container" \
      org.opencontainers.image.description="Fedora Shell for Home Assistant"

ENTRYPOINT ["/usr/local/bin/fedora-shell"]

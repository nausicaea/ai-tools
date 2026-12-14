FROM node:24-bookworm-slim@sha256:115c0283a4266dd3efe6c0cd3841738842d8fd66fb8b4fd2eebbaee2ff7d27b8
# REA needs a procps-compatible `ps` on Linux.
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates procps \
  && rm -rf /var/lib/apt/lists/*
# renovate: datasource=npm depName=rea-agents
ARG REA_VERSION=7.1.0
# --ignore-scripts also skips the optional Frida download.
RUN npm install -g --ignore-scripts "rea-agents@${REA_VERSION}"
USER node
WORKDIR /workspace
ENTRYPOINT ["rea"]

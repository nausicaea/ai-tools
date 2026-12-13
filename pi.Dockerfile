FROM node:24-bookworm-slim@sha256:115c0283a4266dd3efe6c0cd3841738842d8fd66fb8b4fd2eebbaee2ff7d27b8
# Debian installs fd as `fdfind`. Pi's find tool looks for `fd`.
RUN apt-get update \
  && apt-get install -y --no-install-recommends bash ca-certificates git ripgrep fd-find \
  && ln -s /usr/bin/fdfind /usr/local/bin/fd \
  && rm -rf /var/lib/apt/lists/*
RUN npm install -g --ignore-scripts @earendil-works/pi-coding-agent@1.9.0
# Pre-create mount points owned by `node`, so the named volumes
# inherit that ownership when Docker first populates them.
RUN mkdir -p /workspace /home/node/.pi/agent \
  && chown -R node:node /workspace /home/node/.pi
USER node
WORKDIR /workspace
ENTRYPOINT ["pi"]

# Targets:
#   rea         REA without Ghidra (default in compose.yml)
#   rea-ghidra  REA with Ghidra and a JDK, for native decompilation

# JDK for Ghidra. Only /opt/java/openjdk is used: Temurin builds it for
# old glibc versions, so it runs on the Debian base below.
FROM eclipse-temurin:25-jdk@sha256:a3004be8af9de358fb952d3535a3c3475d16d32430b9dff29f91a6fb8f9c8677 AS jdk

# Downloads Ghidra and builds its native components when the release has
# none for the target architecture. Same base as the runtime, so the built
# binaries link against the same glibc.
FROM node:24-bookworm-slim@sha256:115c0283a4266dd3efe6c0cd3841738842d8fd66fb8b4fd2eebbaee2ff7d27b8 AS ghidra
ARG TARGETARCH
# The release file name contains the build date, so update the three
# values together. The digest is on the GitHub release page.
# renovate: datasource=github-releases depName=NationalSecurityAgency/ghidra extractVersion=^Ghidra_(?<version>.+)_build$
ARG GHIDRA_VERSION=12.2
ARG GHIDRA_DATE=20261016
ARG GHIDRA_SHA256=2c2cd776db3c1f6a097ba418922378ac3649cadd5e844a6f5f088ae628a7be67
# auto: build the natives only where the release has none (Linux arm64).
# true: always build them, for example to test the build on amd64.
ARG GHIDRA_BUILD_NATIVES=auto
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"
COPY --from=jdk /opt/java/openjdk /opt/java/openjdk
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl unzip g++ make \
  && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL -o /tmp/ghidra.zip \
    "https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_${GHIDRA_VERSION}_build/ghidra_${GHIDRA_VERSION}_PUBLIC_${GHIDRA_DATE}.zip" \
  && echo "${GHIDRA_SHA256}  /tmp/ghidra.zip" | sha256sum -c - \
  && unzip -q /tmp/ghidra.zip -d /tmp \
  && mv "/tmp/ghidra_${GHIDRA_VERSION}_PUBLIC" /opt/ghidra \
  && rm /tmp/ghidra.zip
# Ghidra puts the binaries in build/os/<platform>/ of each module and
# prefers them to os/<platform>/. The Gradle wrapper downloads Gradle.
# Only the binaries stay: object files and the Gradle home are removed.
WORKDIR /opt/ghidra/support/gradle
RUN case "${TARGETARCH}" in \
      amd64) platform=linux_x86_64 ;; \
      arm64) platform=linux_arm_64 ;; \
      *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
  && if [ "${GHIDRA_BUILD_NATIVES}" = true ] \
      || { [ "${GHIDRA_BUILD_NATIVES}" = auto ] \
        && [ ! -e "/opt/ghidra/Ghidra/Features/Decompiler/os/${platform}" ]; }; then \
    ./gradlew --no-daemon buildNatives \
    && find /opt/ghidra -type d -name build -prune -print0 \
      | while IFS= read -r -d '' dir; do \
        find "$dir" -mindepth 1 -maxdepth 1 ! -name os -exec rm -rf {} +; \
      done \
    && rm -rf /root/.gradle /opt/ghidra/support/gradle/.gradle; \
  fi \
  && find /opt/ghidra/Ghidra/Features/Decompiler -path "*/os/${platform}/decompile" -perm -u+x \
    | grep -q .

FROM node:24-bookworm-slim@sha256:115c0283a4266dd3efe6c0cd3841738842d8fd66fb8b4fd2eebbaee2ff7d27b8 AS rea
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

FROM rea AS rea-ghidra
COPY --from=jdk /opt/java/openjdk /opt/java/openjdk
COPY --from=ghidra /opt/ghidra /opt/ghidra
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"
ENV GHIDRA_INSTALL_DIR=/opt/ghidra
ENV REA_ANALYSIS_PROVIDER=ghidra

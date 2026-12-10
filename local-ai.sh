#!/bin/sh
#
# Run a LocalAI server in the foreground.
#
# Every setting is an environment variable that LocalAI reads natively
# (see `local-ai run --help`). This script only fills in defaults, so any
# variable already set in the environment wins:
#
#   LOCALAI_ADDRESS=127.0.0.1:9090 LOCALAI_LOG_LEVEL=debug ./local-ai.sh
#
# Extra arguments are passed to `local-ai run` (e.g. model URLs to load).
# The server is exec'd, never daemonized: it stays attached to this terminal,
# and Ctrl-C / SIGTERM reach it directly for a graceful shutdown.

set -eu

# --- Wrapper-only settings ---------------------------------------------------

# Root directory for all LocalAI state.
: "${LOCALAI_HOME:=$HOME/.localai}"

# LocalAI binary: explicit override, then PATH, then the installer's location.
if [ -z "${LOCALAI_BIN:-}" ]; then
    LOCALAI_BIN=$(command -v local-ai 2>/dev/null || printf '%s' "$LOCALAI_HOME/bin/local-ai")
fi

# --- Storage (keep everything under LOCALAI_HOME, off the temp dir) ----------

: "${LOCALAI_MODELS_PATH:=$LOCALAI_HOME/models}"
: "${LOCALAI_BACKENDS_PATH:=$LOCALAI_HOME/backends}"
: "${LOCALAI_DOWNLOAD_STAGING_PATH:=$LOCALAI_HOME/downloads}"
: "${LOCALAI_DATA_PATH:=$LOCALAI_HOME/data}"
: "${LOCALAI_CONFIG_DIR:=$LOCALAI_HOME/configuration}"
: "${LOCALAI_GENERATED_CONTENT_PATH:=$LOCALAI_HOME/generated}"
: "${LOCALAI_UPLOAD_PATH:=$LOCALAI_HOME/uploads}"

# --- Network: loopback only ---------------------------------------------------

: "${LOCALAI_ADDRESS:=127.0.0.1:8080}"

# --- Security -----------------------------------------------------------------

: "${LOCALAI_AUTH:=true}"                        # user accounts + API keys
: "${LOCALAI_SUBTLE_KEY_COMPARISON:=true}"       # constant-time API key checks
: "${LOCALAI_REQUIRE_BACKEND_INTEGRITY:=true}"   # reject unverified backends
: "${LOCALAI_TORRENT_MODE:=webseed}"             # HTTP seeds only; no peer sockets

# --- Logging ------------------------------------------------------------------

: "${LOCALAI_LOG_LEVEL:=info}"

# --- Resources ----------------------------------------------------------------

# Unload models idle for 15 minutes to give memory back to the system.
: "${LOCALAI_WATCHDOG_IDLE:=true}"
: "${LOCALAI_WATCHDOG_IDLE_TIMEOUT:=15m}"

# Half-precision KV cache by default (GPU / Apple Metal friendly).
: "${LOCALAI_F16:=true}"

# Keep long prompt caches on disk (under the data path) across restarts.
: "${LOCALAI_PROMPT_CACHE_DISK:=true}"

# Threads = physical performance cores; hyperthreads/efficiency cores slow
# inference down.
if [ -z "${LOCALAI_THREADS:-}" ]; then
    LOCALAI_THREADS=$(
        sysctl -n hw.perflevel0.physicalcpu 2>/dev/null ||
            sysctl -n hw.physicalcpu 2>/dev/null ||
            nproc 2>/dev/null ||
            echo 4
    )
fi

export \
    LOCALAI_MODELS_PATH LOCALAI_BACKENDS_PATH LOCALAI_DOWNLOAD_STAGING_PATH \
    LOCALAI_DATA_PATH LOCALAI_CONFIG_DIR LOCALAI_GENERATED_CONTENT_PATH \
    LOCALAI_UPLOAD_PATH LOCALAI_ADDRESS LOCALAI_AUTH \
    LOCALAI_SUBTLE_KEY_COMPARISON LOCALAI_REQUIRE_BACKEND_INTEGRITY \
    LOCALAI_TORRENT_MODE LOCALAI_LOG_LEVEL LOCALAI_WATCHDOG_IDLE \
    LOCALAI_WATCHDOG_IDLE_TIMEOUT LOCALAI_F16 LOCALAI_PROMPT_CACHE_DISK \
    LOCALAI_THREADS

# --- Preflight ----------------------------------------------------------------

if [ ! -x "$LOCALAI_BIN" ]; then
    echo "local-ai.sh: LocalAI binary not found or not executable: $LOCALAI_BIN" >&2
    echo "local-ai.sh: install LocalAI or set LOCALAI_BIN" >&2
    exit 127
fi

# State directories hold chats, uploads and the auth database: private to us.
umask 077
mkdir -p \
    "$LOCALAI_MODELS_PATH" "$LOCALAI_BACKENDS_PATH" "$LOCALAI_DOWNLOAD_STAGING_PATH" \
    "$LOCALAI_DATA_PATH" "$LOCALAI_CONFIG_DIR" "$LOCALAI_GENERATED_CONTENT_PATH" \
    "$LOCALAI_UPLOAD_PATH"

# --- Run (foreground) ---------------------------------------------------------

exec "$LOCALAI_BIN" run "$@"

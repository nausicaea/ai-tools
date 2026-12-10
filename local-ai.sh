#!/bin/sh

localai_home="$HOME/.localai"

exec local-ai run \                                                                                                                                                                                                     main ✭ ✱
    --models-path "$localai_home/models" \
    --backends-path "$localai_home/backends" \
    --address 127.0.0.1:8080 \
    --log-level info \
    --data-path "$localai_home/data" \
    --localai-config-dir "$localai_home/configuration" \
    --generated-content-path "$localai_home/generated" \
    --upload-path "$localai_home/uploads" \
    --use-subtle-key-comparison=true \
    --auth-enabled

#!/bin/sh
# Check the two mounts, create pf's folders on them, then run pf.
# Python's tempfile silently falls back to /tmp when TMPDIR is missing, so the folders must exist
# before pf starts: block hashes for a large `pf work` job would otherwise land in /tmp.
set -eu

for mount in /state /data; do
    if ! touch "$mount/.pf-write-test" 2>/dev/null; then
        echo "pf-entrypoint: $mount is not writable by uid $(id -u). Bind-mount a host folder owned by" \
            "that user (see docker/README.md), e.g. -v /srv/pirateface$mount:$mount" >&2
        exit 64
    fi
    rm -f "$mount/.pf-write-test"
done

mkdir -p "$XDG_CONFIG_HOME" "$PF_CACHE" "$PIRATEFACE_SEEDS" "$TMPDIR" "$HF_HOME"
exec pf "$@"

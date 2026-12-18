# Pirate Face client image: `pf` as the entrypoint, built from this checkout.
#
#   docker build -f docker/Dockerfile -t pirateface .
#
# Storage is two bind mounts and nothing else (see docker/README.md):
#   /state  small: account key, pf work checkpoints and block hashes, caches, temp files
#   /data   large: the Smart Seeding folder and the Hugging Face cache
# Run the container with a read-only root filesystem: anything written outside those
# two mounts then fails instead of growing the container's layer.

FROM docker.io/library/python:3.13-slim AS build
WORKDIR /src
COPY pyproject.toml README.md LICENSE ./
COPY src ./src
RUN pip wheel --no-cache-dir --no-deps --wheel-dir /wheels .

FROM docker.io/library/python:3.13-slim
COPY --from=build /wheels /wheels
RUN pip install --no-cache-dir /wheels/*.whl && rm -rf /wheels
COPY docker/entrypoint.sh /usr/local/bin/pf-entrypoint
RUN chmod 755 /usr/local/bin/pf-entrypoint

# Every path pf, Hugging Face or Python writes is under /state or /data.
ENV HOME=/state \
    XDG_CONFIG_HOME=/state/config \
    PF_CACHE=/state/cache \
    PIRATEFACE_SEEDS=/state/seeds \
    TMPDIR=/state/tmp \
    HF_HOME=/data/hf \
    PF_LISTEN=0.0.0.0:6881,[::]:6881 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# No VOLUME: Docker would create anonymous volumes for any mount left out. Without one, a missing
# mount leaves /state or /data on the read-only root, and pf-entrypoint stops with an error.
USER 1000:1000
EXPOSE 6881/tcp 6881/udp
ENTRYPOINT ["pf-entrypoint"]
CMD ["--help"]

# Running pf in a container

The image runs `pf work` or `pf smart-seed` unattended. It is built so that **disk use can only grow in the two host folders you choose**. Nothing accumulates inside Docker's own storage.

## Storage: two host folders, nothing else

| Mount | Holds | Size |
|---|---|---|
| `/state` | account key, `pf work` lease and checkpoints, caches, temp files | small, plus **0.2 % of the largest `pf work` job** (its block hashes: about 1 GB for a 500 GB model, 10 GB for 5 TB) |
| `/data` | the Smart Seeding folder (`/data/fleet`) and the Hugging Face cache (`/data/hf`, for `pf download`) | your `--budget`, plus whatever you download |

Guarantees that keep this true:

- **Read-only root filesystem** (`read_only: true` / `--read-only`). A write anywhere else fails with "Read-only file system" instead of quietly growing the container.
- **`/tmp` is a 64 MB tmpfs**, for libraries that ignore `TMPDIR`. It fills up and errors rather than spilling to disk. pf's own temp files go to `/state/tmp`.
- **Bind mounts only.** The image declares no `VOLUME`, so Docker never creates anonymous volumes, and compose sets `create_host_path: false`: a mistyped path is an error, not a new root-owned folder somewhere.
- **The entrypoint checks both mounts** before starting pf, and exits with code 64 and a message if either is missing or not writable.
- **Logs are capped**: compose uses Docker's `local` log driver, 3 × 10 MB. Docker's default (`json-file`, unlimited) keeps every progress line pf prints, forever.

## Docker Compose

```sh
cp docker/.env.example docker/.env      # set PF_STATE, PF_DATA, PUID/PGID, PF_BUDGET, key
mkdir -p /srv/pirateface/state /srv/pirateface/data
chown 1000:1000 /srv/pirateface/state /srv/pirateface/data     # = PUID:PGID
docker compose -f docker/compose.yaml --profile smart-seed up -d --build
docker compose -f docker/compose.yaml --profile work up -d --build
```

The account key comes from `PIRATEFACE_KEY` in `.env`, or from the file `$PF_STATE/config/pirateface/key`.

Smart Seeding publishes port 6881 (TCP and UDP) for incoming peers; change it with `PF_PORT`.

### Unraid

Use `PUID=99`, `PGID=100`, and put `PF_DATA` on the array or pool you want to pledge (e.g. `/mnt/user/pirateface`), and `PF_STATE` on appdata (`/mnt/user/appdata/pirateface`).

## docker run

```sh
docker build -f docker/Dockerfile -t pirateface .
docker run -d --name pf-smart-seed --restart unless-stopped \
  --read-only --tmpfs /tmp:size=64m --cap-drop ALL --security-opt no-new-privileges:true \
  --user 1000:1000 --log-driver local --log-opt max-size=10m --log-opt max-file=3 \
  -v /srv/pirateface/state:/state -v /srv/pirateface/data:/data \
  -e PIRATEFACE_KEY=... -p 6881:6881/tcp -p 6881:6881/udp \
  pirateface seed --budget 100G --dir /data/fleet
```

## Podman (rootless)

Rootless Podman runs without a root daemon, which adds isolation if you want it. The same image works, with three differences:

```sh
podman build -f docker/Dockerfile -t pirateface .
podman run -d --name pf-smart-seed \
  --read-only --tmpfs /tmp:size=64m --cap-drop ALL --security-opt no-new-privileges \
  --userns=keep-id --user "$(id -u):$(id -g)" \
  --log-driver k8s-file --log-opt max-size=10m \
  -v /srv/pirateface/state:/state -v /srv/pirateface/data:/data \
  -e PIRATEFACE_KEY=... -p 6881:6881/tcp -p 6881:6881/udp \
  localhost/pirateface seed --budget 100G --dir /data/fleet
```

- `--userns=keep-id` plus your own `--user`, so files in the two folders are owned by you and not by a remapped UID.
- Podman has no `local` log driver: use `k8s-file` with `max-size`, or `journald` (rotated by journald's own limits).
- `--cpuset-cpus` needs the cpuset cgroup controller delegated to your user. If it isn't, pin with `taskset -c 0-3 podman run …` instead.

## Checking disk use

```sh
du -sh /srv/pirateface/state /srv/pirateface/data     # all of pf's data
docker ps -s --filter name=pf-                        # container layer: stays at a few kB
docker system df                                      # images: ~275 MB for this one
```

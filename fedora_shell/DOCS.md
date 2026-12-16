# Fedora Shell documentation

## Configuration and access

Set these options before the first start, then open **Web UI** from the add-on
page as a Home Assistant administrator. No separate terminal password or
published host port is needed.

- `username` (default: `shell`): 1 to 31 characters. Start with a lowercase
  ASCII letter or `_`; then use lowercase letters, digits, `_`, or `-`.
- `uid` (default: `1000`): numeric UID and primary GID, from `1000` to `60000`
  inclusive.

Names and IDs must not conflict with accounts or groups in the image. After
initialization, the add-on refuses a change to either option rather than
silently switching accounts or recursively changing file ownership. Restore
the original options if this happens.

All terminal sessions share this account and can read its files. The shell
has no `sudo`, host mounts, Docker socket, or Home Assistant API access
granted by the add-on. Keep protection mode enabled. Startup and service logs
are available on the add-on's **Log** tab; forwarding those logs is a deployment
choice for your existing collector, if you have one.

## Persistence and backups

`$HOME` points to `/data/home`. Supervisor retains `/data` through add-on
restarts, container rebuilds, image updates, and normal HA OS/Supervisor
upgrades. Keep repositories, dotfiles, virtual environments, and user-installed
tools under `$HOME` to retain them. Files written elsewhere in the container,
including system packages, are not part of the persisted home.

**Uninstalling the add-on removes its data, including the home directory.**
Take a Home Assistant backup that includes this add-on before uninstalling or
migrating it. Backups can contain private files from your home; protect them.

## Extend the image privately

Put additional system packages in a Dockerfile in your own repository, not in a
running container or a `docker commit`. Pin a published version (or its GHCR
manifest digest):

```dockerfile
FROM ghcr.io/locoxella/ha-fedora-container:1.0.0
RUN dnf -y install ripgrep && dnf clean all
```

Keep the inherited entrypoint. In your own add-on, use a distinct slug and the
same ingress and account options. Either omit `image` for a local development
build, or build and publish your own image for each supported architecture and
point your add-on's `image` and `version` at it. If building externally, set
`io.hass.arch` and `io.hass.version` for your image. A separate add-on has its
own `/data`; it does not automatically inherit this add-on's home.

Keep personal configuration and credentials outside both images and the public
repository. Provision them at runtime using your own private setup, and limit
who can access the terminal and backups.

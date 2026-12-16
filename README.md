# Fedora Shell for Home Assistant

Fedora Shell is a Home Assistant add-on that opens an unprivileged Fedora
terminal in your browser. The entire shell user's home lives in the add-on's
persistent data, not in the container image. Prebuilt images support `amd64`
and `aarch64`.

## Install

1. In Home Assistant, open **Settings > Add-ons > Add-on Store**.
2. In the store menu, select **Repositories** and add
   `https://github.com/Locoxella/ha-fedora-container`.
3. Install **Fedora Shell**. Set a username and UID in **Configuration** before
   the first start, or keep the defaults (`shell`, `1000`).
4. Start the add-on and select **Open Web UI**.

The image for the listed version must be published before installation.
See the [add-on documentation](fedora_shell/DOCS.md) for persistence,
backups, security, and private extensions.

## Validate and release

Pull requests validate metadata and build and test both architectures on
native GitHub runners. To run the container checks locally on `amd64`:

```shell
docker build --build-arg BUILD_ARCH=amd64 --build-arg BUILD_VERSION=1.0.0 \
  -t ha-fedora-shell:local-test fedora_shell
bash tests/smoke.sh ha-fedora-shell:local-test
```

The smoke test needs Docker and a free `172.30.32.0/29` test subnet. Do not
run it on a Home Assistant host.

For a release, update `version` in `fedora_shell/config.yaml` and the
changelog through a PR. After merging, push the matching SemVer tag
(for example, `v1.0.0`) on the default branch's commit. The workflow tests both
images and publishes a single multi-architecture GHCR tag without the `v`
prefix. Supervisor pulls that tag; it does not build the image on the device.

GHCR creates new packages as private even for public repositories. On the first
release, set the linked GHCR package to **Public** in its package settings,
then rerun the failed publication job to verify anonymous access. Announce the
release only after that check passes.

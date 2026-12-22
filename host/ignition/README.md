# Host Ignition Provisioning (`uCore` / `bootc`)

Declarative one-time bare-metal provisioning configs (Butane YAML → Ignition JSON) for hosts running our custom immutable images from [`ublue-bootc-images`](https://github.com/bar2sek/ublue-bootc-images).

## Security Hygiene

- Only `*.example.bu` templates (with `__SSH_PUBKEY__` placeholders) are tracked in Git.
- Rendered `*.bu` and `*.ign` files are gitignored so personal SSH keys never enter Git history.

## Provisioning `garage-nas` (Ryzen 7 3800X)

### 1. Make GHCR Image Public (One-Time)
Verify `ghcr.io/bar2sek/ucore-server` is set to **Public** in GitHub Packages (`https://github.com/users/bar2sek/packages/container/ucore-server/settings`) so first-boot rebase pulls without credentials.

### 2. Render & Transpile `garage-nas.ign` on Your Mac
From `personal-technology/host/ignition`:

```bash
PUBKEY="$(cat ~/.ssh/id_ed25519.pub)"
sed "s|__SSH_PUBKEY__|${PUBKEY}|g" garage-nas.example.bu > garage-nas.bu
nix shell nixpkgs#butane --command butane --pretty --strict garage-nas.bu > garage-nas.ign
```

### 3. Serve `garage-nas.ign` Over LAN (Simplest Method)
From `personal-technology/host/ignition`:

```bash
python3 -m http.server 8000
```

### 4. Boot Fedora CoreOS Live ISO & Install to NVMe
1. Flash the latest **Fedora CoreOS Live ISO** (`x86_64`) to a USB stick (e.g., via Balena Etcher or `dd`) and boot `garage-nas` from it.
2. Verify `/dev/nvme0n1` is the 1TB Sabrent Rocket NVMe (`lsblk -o NAME,SIZE,MODEL`) and that none of the SATA drives are targeted.
3. Run `coreos-installer` pulling your Ignition file from your Mac's LAN IP:

```bash
sudo coreos-installer install /dev/nvme0n1 --ignition-url http://<MAC_LAN_IP>:8000/garage-nas.ign --insecure-ignition
sudo reboot
```

4. Unplug the USB stick. On first boot, `ucore-autorebase.service` automatically pulls `ghcr.io/bar2sek/ucore-server:stable`, rebases the OS, and reboots one final time into your immutable `uCore` server (~2–4 minutes).
5. SSH in as `admin@<garage-nas-ip>` and verify `bootc status`, `zfs --version`, `sanoid --version`, and `docker --version`.

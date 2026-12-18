---
title: "Brewfile + Ansible Migration Plan (Replacing nix-darwin & Home Manager)"
date: 2026-12-09
tags:
  - macos
  - ansible
  - homebrew
  - declarative
  - migration
status: in-progress
aliases:
  - "nix-mac to Ansible"
  - "Brewfile Ansible Mac Plan"
---

# 🍺 Brewfile + Ansible Migration Plan (Replacing `nix-darwin` & Home Manager)

> [!IMPORTANT]
> **Status: Planned / Parked behind homelab consolidation.** `nix-mac` is running reliably today, so this migration stays queued until the `pc-node-04` Ubuntu + Ansible + Docker Compose + AWS Hybrid build ([[115-single-node-hybrid-consolidation|docs/115]]) is complete.

---

## 1. Overview & Rationale

Once `pc-node-04` moves to **Ubuntu LTS + Ansible + Docker Compose**, maintaining `nix-darwin` and `home-manager` strictly for a single MacBook Pro leaves Nix as an isolated one-off skill. Migrating the Mac workstation to **Homebrew `Brewfile` + Ansible + Git + `just`** delivers:

- **One shared automation toolset across laptop and homelab:** The exact same Ansible YAML patterns, roles, and Git workflow used on `pc-node-04` (and in enterprise environments) manage the Mac.
- **Zero Nix friction:** Eliminates Nix-specific VS Code workarounds (`vscode-bicep` `protoc` overrides, read-only `/nix/store` `.NET 10` runtime paths) while keeping the exact same `just switch` daily UX.

---

## 2. Exact Feature Parity Audit (`flake.nix`, `darwin.nix`, `home.nix`)

Audited against the current `nix-mac/templates/` definitions:

| Current `nix-mac` Capability | Current Implementation | `Brewfile` + Ansible Replacement | Parity Notes |
| :--- | :--- | :--- | :--- |
| **GUI Apps & Core Cloud CLIs** | `darwin.nix` `homebrew` (`cleanup = "zap"`, 19 GUI casks, 5 formulas, `hashicorp/tap`) | `Brewfile` + `brew bundle --cleanup --zap` | **100% 1-to-1.** Unlisted apps/brews are still pruned automatically. |
| **User CLIs & Zsh Plugins** | `home.nix` `home.packages` (`uv`, `ripgrep`, `fd`, `jq`, `htop`, `tree`, `gh`, `fzf`, `eza`, `bat`, `zoxide`, `direnv`, `zsh-powerlevel10k`, `ansible`, `sops`, `age`, `yamllint`, `tflint`, `rclone`, `granted`, `just`, `git`, `nerd-fonts.jetbrains-mono`, plus optional K8s CLIs) | `Brewfile` (`brew` formulas + `zsh-autosuggestions` / `zsh-syntax-highlighting` + `font-jetbrains-mono-nerd-font`) | **100% 1-to-1.** Drop `nixfmt`; prune `talosctl` / `cilium-cli` / `claude-code` if no longer needed. |
| **macOS System Defaults** | `darwin.nix` `system.defaults` (Finder, Trackpad, Screencapture, Control Center, Dark Mode, `NSGlobalDomain`, WindowManager, Microsoft Edge telemetry/search, CrashReporter, AdLib) | Ansible `community.general.osx_defaults` role | **100% 1-to-1.** Triggers `cfprefsd` / `Finder` / `Dock` refresh handlers only on change. |
| **Ordered Dock Layout** | `darwin.nix` `system.defaults.dock.persistent-apps` (22-app sequence) | `dockutil` (in `Brewfile`) + Ansible Dock role | **100% 1-to-1.** Updates OpenBoard path from `/Applications/Nix Apps/OpenBoard.app` to `/Applications/OpenBoard.app`. |
| **Application Firewall** | `darwin.nix` `networking.applicationFirewall` (`enable`, `allowSigned`, `enableStealthMode`) | Ansible `socketfilterfw` tasks | **100% 1-to-1.** |
| **Hardware & Printer Tweaks** | `darwin.nix` `postActivation` (`hidutil` reset, ZSA Voyager `Ctrl <-> Cmd` `defaults -currentHost`, Brother `DCP-7065DN` `lpadmin` / `lpoptions`) | Ansible `hardware_printer` role | **100% 1-to-1.** |
| **Dotfiles & App Configs** | `home.nix` (`~/.zshrc`, `~/.zprofile`, `~/.p10k.zsh`, `~/Justfile`, `~/.config/git/config`, `~/.config/gh/config.yml`, `~/.ssh/config`, `~/.config/ghostty/config`, Tailscale CLI symlink, Google Drive Antigravity plugin symlinks, OpenBoard plugin JSONs) | Ansible `template` / `copy` / `file` tasks | **100% 1-to-1.** Convergent on every `just switch`. |
| **Custom OpenBoard DMG** | 27-line Nix derivation in `darwin.nix` unpacking APFS DMG via `7zz` | ~15-line Ansible task: pinned GitHub release URL + SHA-256 verify + `7zz` extract to `/Applications/OpenBoard.app` + symlink CLI | Updates `mcp_config.json` path from `/run/current-system/sw/bin/openboard` to `/usr/local/bin/openboard` (or `$HOME/.local/bin/openboard`). |
| **VS Code Settings & Extensions** | `home.nix` `programs.vscode` (`settings.json` + `nix-vscode-extensions` list + `.overrideAttrs` / `.NET 10` workarounds) | Ansible `template` for `settings.json` + extension convergence (`code --install-extension` / prune unlisted via `code --list-extensions` diff) | **Improves on Nix:** drops the `vscode-bicep` `protoc` override and custom `.NET 10` path workaround completely. |
| **Local Linux Containers *(Optional)*** | OrbStack cask | Keep OrbStack **or** adopt Apple's native `apple/container` (micro-VM per container on macOS 26+) | Great for quick one-off Linux/Ansible tests on Mac; multi-service Compose stacks stay on `pc-node-04`. |

---

## 3. Accepted Trade-Offs vs. `nix-darwin`

- **No atomic `flake.lock` rollback:** `nix-darwin` pins every CLI package to exact commits and supports single-command generation rollbacks. With `Brewfile` + Ansible, rollbacks mean `git revert` + re-running `just switch`. Accepted: atomic OS rollbacks have never been needed on this workstation, and Git + idempotent Ansible still exceeds standard laptop setups.
- **Convergent-on-run vs. read-only `/nix/store`:** Files like VS Code `settings.json`, `~/.zshrc`, `~/.config/ghostty/config`, and `~/Justfile` will be written with `mode: "0444"` (read-only guardrail) by default so accidental UI/manual edits are blocked between `just switch` runs, matching the `home-manager` read-only feel.
- **Rolling Homebrew formulas:** Accepted — GUI casks and core cloud CLIs (`awscli`, `terraform`, `azure-cli`) already update via Homebrew today.

---

## 4. Target Directory Layout & Daily Workflow

```text
personal-technology/
└── mac-workstation/                 # Replaces nix-mac/templates/ after cutover
    ├── Brewfile                     # All casks, taps, CLI formulas, fonts, dockutil
    ├── Justfile                     # `just switch`, `just check`, `just update`
    ├── bootstrap.sh                 # Installs Xcode CLT, Homebrew, and Ansible on a fresh Mac
    └── ansible/
        ├── ansible.cfg
        ├── inventory.ini            # localhost ansible_connection=local
        ├── playbook.yml
        └── roles/
            ├── homebrew/            # Runs `brew bundle --cleanup --zap`
            ├── macos_defaults/      # Finder, Trackpad, Dark Mode, WindowManager, Edge, Firewall
            ├── dock/                # `dockutil` ordered Dock convergence
            ├── hardware_printer/    # ZSA Voyager mapping, `hidutil`, Brother printer
            ├── openboard/           # Pinned DMG + SHA-256 + 7zz extract + MCP config
            ├── dotfiles/            # zsh, p10k, Justfile, git, gh, ssh, ghostty, Tailscale link
            ├── antigravity_plugins/ # Google Drive private plugins symlink loop
            └── vscode/              # `settings.json` template + extension install/prune diff
```

Daily workflow remains unchanged: edit YAML or `Brewfile` in Git, run `just check` (`ansible-playbook --check --diff`), and apply with `just switch`.

---

## 5. Phased Cutover & Clean Nix Removal Runbook

### Phase 1 — Build & Dry-Run Parity *(While `nix-mac` Stays Active)*

1. Author `Brewfile` and all Ansible roles directly from the current `nix-mac/templates/` definitions.
2. Run `ansible-playbook --check --diff` against `localhost` to confirm every setting, cask, and file path converges cleanly.

### Phase 2 — Pre-Switch Safety Check

1. Confirm a fresh Time Machine backup has completed to the garage Synology NAS.
2. Confirm unmanaged local secrets and auth directories exist intact outside `/nix` (`~/.zshrc.local`, `~/.ssh/id_ed25519*`, `~/.aws/`, `~/.config/gh/hosts.yml`).

### Phase 3 — Remove `nix-darwin` & Uninstall Determinate Nix

1. Uninstall Determinate Nix cleanly using its built-in uninstaller to remove `/nix`, its APFS volume, launch daemons, and `/etc/zshenv` hooks:

```bash
/nix/nix-installer uninstall
```

2. Remove any dangling `home-manager` symlinks in `~` that previously pointed into `/nix/store` (e.g., `~/.zshrc`, `~/.zprofile`, `~/.p10k.zsh`, `~/Justfile`, `~/.config/git/config`, `~/.config/gh/config.yml`, `~/.ssh/config`, `~/.config/ghostty/config`, VS Code `settings.json` / extensions symlink, and OpenBoard plugin JSONs) after confirming none are unmanaged user files.

### Phase 4 — Converge with `Brewfile` + Ansible (`just switch`)

1. Run `brew bundle --cleanup --zap` and apply the Ansible playbook (`just switch`).
2. Reload the shell (`exec zsh`) and verify:
   - Core CLIs (`aws`, `terraform`, `ansible`, `uv`, `just`, `gh`, `granted`, `tailscale`).
   - OpenBoard app, `openboard mcp`, and Google Drive Antigravity plugin symlinks.
   - VS Code extensions (including Bicep and MSSQL running without Nix workarounds).
   - Ordered Dock, ZSA Voyager `Ctrl ↔ Cmd` swap, and Brother `DCP-7065DN` network printer.

### Phase 5 — Cleanup & Archive

1. Remove the stale `~/.config/nix-darwin/` symlink.
2. Archive or retire `nix-mac/templates/` and update the workstation playbook section in `AGENTS.md`.

---

## 6. Related Documents

- [[Index|Mac AI Workstation Index]]
- [[Declarative macOS Setup]]
- [[Nix-Darwin Guide]]
- [[Home Manager Guide]]
- [[Container Strategy]]
- [[115-single-node-hybrid-consolidation|115 - Single-Node Consolidation (`pc-node-04` + AWS Hybrid)]]

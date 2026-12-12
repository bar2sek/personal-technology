# Agent Guidelines: personal-technology

This repo follows the vault-wide rules in the root `AGENTS.md` (if opened standalone: never run `git commit` or `git push`, treat the repo as public-by-default with zero secrets/PII, use self-contained Obsidian `[[wikilinks]]`, and keep OpenBoard boards `LAB` and `CLOUD` synced). Rules specific to this repo:

## 1. Workstation Architecture (`nix-mac/`)
* **Declarative System Invariant:** Zero ad-hoc imperative changes (`brew install`, manual config edits). All system states must be declared in `templates/{flake.nix,darwin.nix,home.nix}` and applied via `just switch`.
* **Flake Sync Protocol:** Update canonical templates in `templates/` (`flake.nix`, `darwin.nix`, `home.nix`, `Justfile`, `p10k.zsh`) first, synchronize to active `~/.config/nix-darwin/` via `just sync`, test via `nix build --dry-run` / `nix eval`, then prompt the user to run `just switch` (which auto-runs `just sync`).

## 2. Enterprise Hybrid Homelab & Personal Tech
* **Declarative Infrastructure Invariant:** Code first across Kubernetes platform services (`infrastructure/`), user apps (`apps/`), Talos machine patches (`talos/patches/`), Terraform modules (`terraform/`), and Ansible playbooks (`ansible/`).
* **Zero Imperative CLI Bootstrap Scripts:** Never introduce ad-hoc setup scripts (`connect.sh`, `setup.sh`, imperative CLI onboarding commands) when declarative equivalents exist. Cloud resources MUST be codified in Terraform (`terraform/<provider>/`), cluster workloads in Kubernetes manifests/Helm, and workstation state in `nix-darwin`.
* **Command Runner & Terraform Cache Hygiene:** Execute cluster and Terraform operations via root `Justfile` shortcuts (`just talos-health`, `just k8s-nodes`, `just tf-plan <dir>`, `just tf-apply <dir>`, `just tf-plan-all`). Never run bare `terraform` inside the vault—the Justfile keeps `TF_DATA_DIR` under `~/.terraform-data/personal-technology/` so `.terraform/` never syncs into Google Drive.

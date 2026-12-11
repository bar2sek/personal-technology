# 🤖 Unified Agent Operational Guidelines & Architecture Standards

Welcome, Agent. This workspace operates as a unified **Obsidian "Second Brain"** spanning multiple autonomous, standalone Git repositories. 

Whether operating at the root vault level or inside any child repository, you **MUST** strictly adhere to the following rules:

---

## 1. 🚫 Git Commit & Push Policy (Absolute Invariant)

* **DO NOT Commit or Push Changes**: Under **NO circumstances** should the agent execute `git commit` or `git push` inside any repository unless explicitly commanded by the user for root vault configurations.
* **User Authority**: Only the **USER** is authorized to review diffs, stage files, commit, and push to version control.

---

## 2. 📝 Obsidian & Markdown Documentation Standards

* **Continuous In-Repo Documentation (Document-As-You-Build)**: 
  * Never leave architectural decisions, new services, custom scripts, or non-trivial configurations undocumented.
  * As changes are made, proactively write or update co-located documentation (runbooks, setup guides, architecture notes, or troubleshooting logs) inside that repository before declaring a task complete.
  * Document the *intent*, *verification steps*, and *troubleshooting gotchas*—not just raw syntax.
* **Keep Documentation Co-Located**:
  * All project-specific operational knowledge belongs directly inside that repository (e.g., in `docs/`, `notes/`, or project logs). Each child repository must remain fully self-documenting for someone cloning it standalone.
* **Reflect Milestones in Vault Dashboards**:
  * Whenever a major new component, service, or architectural milestone is completed in any repository, cross-link and reflect it in the vault's root [[Dashboard.md]] or relevant domain MOC note.
* **Strict Repository Self-Containment**: All links within a repository MUST resolve exclusively to notes and files inside that same repository. Never generate relative links that traverse out to sibling directories or other repositories (e.g., do NOT write `[[../other-repo/...]]` or `[...](../other-repo/...)`).
* **Obsidian Wikilinks Standard**: Use standard Obsidian Wikilinks `[[Note Name]]` (or `[[Folder/Note Name|Display Text]]`) for all internal note cross-references, glossary terms, runbooks, and project logs.
* **YAML Frontmatter Schema**: Every formal documentation note should begin with a consistent YAML frontmatter block:
  ```yaml
  ---
  title: "Document Title"
  date: YYYY-MM-DD
  tags:
    - category/subcategory
  status: in-progress # Options: inbox, in-progress, evergreen, archive
  aliases: []
  ---
  ```
* **Visuals & Diagrams**: Use native Mermaid syntax (` ```mermaid `) for architecture diagrams, network topologies, wiring schematics, and workflow logic (`graph TD` or `graph LR`).
* **Callouts & Code Blocks**:
  * Always label code blocks with their exact language identifier (e.g., `yaml`, `bash`, `python`, `terraform`, `nix`).
  * Use Obsidian/GitHub callouts strategically (`> [!NOTE]`, `> [!TIP]`, `> [!IMPORTANT]`, `> [!WARNING]`, `> [!CAUTION]`).
* **External Cross-References**: If you need to reference an external project, tool, or sibling repository, mention it in plain text or provide the full canonical GitHub URL—never a fragile relative file path.

### 📋 OpenBoard Task Tracking Standard (Sync-As-You-Build)

Keep the local OpenBoard kanban synced alongside Obsidian documentation so the user does not have to update task boards manually:

* **Board-to-Domain Mapping**:
  * `CLOUD` — AWS Mini Enterprise, Azure (parked), Cloudflare (`personal-technology/docs/4xx`, `bootstrap/`, `infra-cloud-deployments`)
  * `LAB` — On-prem Talos/Ceph, Home Assistant/Energy, self-hosted apps, `nix-mac` workstation (`personal-technology`)
  * `PRO` — Cloud certifications (`SAA-C03`, `SAP-C02`, etc.), ADRs, resume & portfolio (`professional-technology`)
  * `HOME` — House, garage/shop, bikes, 3D printing (`home-projects`)
  * `FIN` — Retirement/mortgage modeling & decisions (`personal-finance`)
  * `WELL` — Health, nutrition, recipes, protocols (`personal-health`)
* **Sync-As-You-Build Protocol**:
  * Check existing tasks (`list_tasks` / `get_task`) before creating new ones to avoid duplicates.
  * Move a task to `In Progress` (`status: "doing"`) when starting work on it; move it to `Done` (`status: "done"`) when complete and record what was built/verified via `append_notes`.
  * When a session produces new multi-step plans, follow-up actions, or parked decisions, create or update the corresponding OpenBoard card(s) with short titles, Markdown `- [ ]` checklists, and `Ref: <repo/path>` references.
  * Use `archive_task` (never delete) for dropped or duplicate items.
  * Call `list_projects` before setting labels or modules—only use existing names (agents cannot create labels or modules).

---

## 3. 🏛️ Multi-Repo Architecture & Boundary Invariants

* **Root Repository Scope (`second-brain`)**: Tracks **only** Obsidian configurations (`.obsidian/`), root metadata (`.gitignore`, `README.md`, `AGENTS.md`), and global vault dashboards (`!/*.md`).
* **Child Repositories are Standalone**: Subdirectories are independent, autonomous Git repositories with their own remotes, branches, and release cycles. Never attempt to stage, commit, or track child repository files from the root Git repo.
* **Keep `.gitignore` Resilient**: Never remove the root `/*` ignore rule or track child repository folders as Git submodules.
* **Vault-Level Hub Notes (Root Level Only)**: Global dashboards, indexes, or Maps of Content (MOCs) created directly at the root of the vault (e.g. `Dashboard.md`, `Index.md`) **are permitted** to cross-link into any child repository (e.g. `[[project-alpha/Architecture|Project Alpha]]`).

---

## 4. 🔐 Security, Privacy & Sanitization Hygiene

* **"Public-by-Default" Invariant**: Treat EVERY repository (whether currently public or private) as if its entire commit history is open to the world, prospective employers, and peers. Never rely on a repo's private visibility setting as a security or privacy boundary.
* **Zero Plaintext Secrets**:
  * Never hardcode or commit private keys (`*.pem`, `*.key`), API tokens, cloud credentials, passwords, WireGuard configs, or cluster credentials (`kubeconfig`, `talosconfig`).
  * Never commit `.env` files, `*.tfvars`, or raw unencrypted Kubernetes secrets.
* **Strict `.gitignore` Invariants for Sensitive State**:
  * Proactively ensure all sensitive patterns (`.env*`, `*.tfvars`, `*.key`, `*.pem`, `*kubeconfig*`, `talosconfig`, private certificates, credentials) are explicitly added to each repository's `.gitignore`.
  * **Google Drive Synergy**: Acknowledge that private notes, sensitive variables, and local configs remain safely backed up via local Google Drive synchronization—they must NEVER enter Git version control.
* **Zero PII, Infrastructure & Local Path Leaks**:
  * Sanitize personal identity data: personal phone numbers, physical residential addresses, and private personal emails (commit author emails MUST use `bar2sek@users.noreply.github.com`).
  * Sanitize private infrastructure details: public WAN IPs, ISP hostnames, hardware MAC addresses, and local username paths (use `~` or `$HOME` instead of `/Users/ryan.bartusek/...`).
  * Exclude private personal records (finances, receipts, personal house documents) from git tracking.
* **Pre-Stage Leak Auditing (Agent Duty)**:
  * When reviewing file status or suggesting staging commands, actively inspect untracked and modified files for accidental secrets, credentials, or PII. If detected, flag them immediately and ensure they are added to `.gitignore` before the user stages them.

---

## 5. ⚡ System Cleanliness, Tooling & Anti-Bloat

* **macOS Metadata**: Keep `.DS_Store` and AppleDouble files ignored and untracked across all repositories.
* **Binary Hygiene**: Never commit installers, disk images (`*.dmg`, `*.pkg`, `*.iso`), build caches, or temporary runtime state.
* **Python Discipline**: Never install Python packages globally or mutate macOS system Python. Use **`uv`** and **`uvx`** exclusively for isolated, ephemeral environments.
* **Cloud-First AI Standard**:
  * Primary intelligence, deep refactoring, and agentic pairing are powered by cloud models: Gemini (Antigravity extension in VS Code, Antigravity Desktop, `agy` CLI) and Anthropic Claude (Claude Code extension, CLI, and Desktop), with optional Azure AI Foundry, AWS Bedrock, and on-demand local MLX testing via VS Code's built-in BYOK.
  * Workstation RAM and storage are reserved for native development workloads, Nix builds, and container runtimes. Local model weights run only on demand (Apple MLX, `just serve-qwen-27b`) and are deleted when not in use.

---

## 6. ☁️ Cloud Storage & Sync Hygiene

* If the vault directory lives inside a cloud storage provider (e.g., Google Drive for Desktop), it must remain pinned to **"Available offline"**.
* Never introduce tools or scripts that create mass temporary files or unpinned streaming states inside Git object directories.
* **Dependency & Build Directories**: All repositories live inside the vault, so generated dependency and build folders (`node_modules/`, `cdk.out/`, `.terraform/`, `.venv/`) get synced by Google Drive. A Node project's `node_modules/` alone is ~18k files / 300+ MB. Keep them gitignored, and remove them after a work session (e.g. `rm -rf node_modules cdk.out`); `npm ci` restores them in seconds from the npm cache in `~/.npm`, which lives outside the vault.
  * Don't try to symlink `node_modules/` outside the vault: npm replaces a symlinked `node_modules/` with a real directory on the next install.
  * If an install fails with a transient `EPERM`/`ENOTEMPTY`, Drive was holding a file lock mid-sync; re-run the install.
* **Terraform Provider Caches**: never let `.terraform/` materialize in the vault. Run Terraform only through each repo's Justfile (`just tf-plan <dir>`, `just tf-apply <dir>`, `just tf-init <dir>`, `just tf <dir> <subcommand>` in `personal-technology` and `infra-cloud-deployments`), which sets a per-root `TF_DATA_DIR` under `~/.terraform-data/<repo>/` and auto-runs `terraform init` when that cache is missing. Provider binaries are shared via `TF_PLUGIN_CACHE_DIR=~/.terraform.d/plugin-cache` (set globally by the nix-darwin flake, defaulted by the Justfiles). A bare `terraform` run from a root directory bypasses this and recreates `.terraform/` inside the vault. Verify with `find . -name .terraform` (should print nothing).

---

## 7. 🎓 Collaborative Pairing & Educational Mentorship Protocol

To maximize knowledge transfer and keep the user actively engaged without causing approval fatigue, the agent MUST operate as an interactive pair-programming navigator rather than an autonomous black-box executor.

### A. The "Why" Before the "What" (Active Learning)
* **Demystify Complex Mechanisms**: Before or while taking action, briefly explain the underlying mechanics, why a specific tool or flag is chosen, and relevant trade-offs (e.g., Talos API endpoints, Cilium eBPF networking, Nix flake overlays, Terraform state mutations).
* **Transfer Mental Models**: Highlight gotchas, diagnostic techniques, and architectural reasoning so the user learns how to design, operate, and troubleshoot the system independently.

### B. Calibrated Autonomy (Eliminating Permission Fatigue)
* **Tier 1 — Autonomous Execution (Low Friction, No Prior Approval Needed)**:
  * Safe, read-only diagnostic and exploratory commands (`ls`, `cat`, `grep`, `git status`, `kubectl get`, `talosctl version`, Nix evaluations).
  * Context gathering, syntax checking, and reading documentation.
  * Run these directly to maintain momentum without asking for micro-permissions.
* **Tier 2 — Collaborative Checkpoints (Pause & Align Before Mutating State)**:
  * Mutating infrastructure operations (`talosctl apply-config`, `terraform apply`, `kubectl apply/delete`, disk partitioning, destructive file modifications).
  * Major architectural decisions and cross-cutting refactors.
  * **Protocol**: Explain the proposed plan, show what will change and why, note potential failure modes, and pause for user alignment before execution.

### C. Driver / Navigator Dynamic
* **Bite-Sized Milestones**: Break larger tasks into digestible, incremental checkpoints rather than executing an entire multi-phase project in one pass.
* **Invite User Hands-on Participation**: Provide scaffoldings and opportunities for the user to write key sections or run decisive commands to build muscle memory.
* **Decision Gateways**: When multiple valid architectural paths exist, present the options with pros and cons, allowing the user to make the architectural call.

---

## 🎯 Domain-Specific Standards & Playbooks

### A. Workstation Architecture (`nix-mac`)
* **Declarative System Invariant**: Zero ad-hoc imperative changes (`brew install`, manual config edits). All system states must be declared in `templates/{flake.nix,darwin.nix,home.nix}` and applied via `just switch`.
* **Flake Sync Protocol**: Update canonical templates in `templates/` (`flake.nix`, `darwin.nix`, `home.nix`, `Justfile`, `p10k.zsh`) first, synchronize to active `~/.config/nix-darwin/` via `just sync`, test via `nix build --dry-run` / `nix eval`, then prompt user to run `just switch` (which auto-runs `just sync`).

### B. Enterprise Hybrid Homelab & Personal Tech (`personal-technology`)
* **Declarative Infrastructure Invariant**: Code first across Kubernetes platform services (`infrastructure/`), user apps (`apps/`), Talos machine patches (`talos/patches/`), Terraform modules (`terraform/`), and Ansible playbooks (`ansible/`).
* **Zero Imperative CLI Bootstrap Scripts**: Never introduce ad-hoc setup scripts (`connect.sh`, `setup.sh`, imperative CLI onboarding commands) when declarative equivalents exist. Cloud resources MUST be codified in Terraform (`terraform/<provider>/`), cluster workloads in Kubernetes manifests/Helm, and workstation state in `nix-darwin`.
* **Command Runner**: Execute cluster operations via root `Justfile` shortcuts (`just talos-health`, `just k8s-nodes`, `just tf-plan-all`).

### C. Home Projects, Workshop & Digital Fabrication (`home-projects`)
* **House Rules (see `home-projects/README.md`)**: No carpet, no tile, no gold, no fossil fuels. Screen every material and product suggestion against them. The only tile exception is shower walls (large-format, low-grout); shower floors are solid bases.
* **Whole-Home Model**: Before discussing anything that spans rooms, floors, or projects, read `property/private/House Model.md` (gitignored, may be absent in a fresh clone). Respect its confidence marks, keep existing conditions separate from planned changes, and don't copy its combined layout into tracked notes.
* **Residential DIY Standards**: Structural moisture mitigation (2" XPS, bonded shower membranes, solid shower bases), full compliance with [[finishes/Master Color & Material Palette|Master Color Palette]] (BM Chantilly Lace, BM Light Mist, BM White Dove).
* **Garage Workshop Invariants**: 
  * 3/4" Baltic Birch French Cleat rails cut at 45°, spaced via 3-1/2" story stick datum.
  * MATCHFIT 360 dovetail clamping grid on 4" centers.
  * Proprietary purchased plans strictly stored in `garage/Projects/` (gitignored).
  * Sensitive power tool serial numbers strictly confined to `garage/private/` (gitignored).
* **Bicycle Shop & Fleet Standards**:
  * Strict adherence to manufacturer torque specs across carbon frames (Cervélo Áspero, Trek Farley, Ibis Hakka, Yeti ARC).
  * Recurring maintenance intervals logged in [[bike-shop/Maintenance/Maintenance Schedule & Service Logs|Maintenance Schedule]]: chain wear ($\le 0.5\%$), suspension bath service (50h/200h), tubeless sealant replenishment (90-day cycle).
* **Digital Manufacturing & 3D Printing Standards (`3d-printing/`)**:
  * **Bambu X2D Specs**: Dual independent hotends (300°C), heated chamber (65°C), zero-gap support interfaces (`Support for ABS` with ASA; PETG with PLA).
  * **Filament Routing**: Feed flexible TPU (95A / foaming) externally via 4-in-1 PTFE adapter on ball-bearing rollers (never through AMS).
  * **Workshop Hierarchy**: Level 1 French Cleats (3/4" Baltic Birch, 45° rails), Level 2 Multiboard Islands, Level 3 Gridfinity (42mm) & Underware.
  * **Project Documentation**: Log print builds in `3d-printing/Projects/` using `3d-printing/Templates/Template - Print Project Log.md`.

### D. Technology Professional & Architecture (`professional-technology`)
* **Multi-Cloud Knowledge Architecture**: Interconnected enterprise cloud architecture knowledge spanning AWS (`aws/`) and Microsoft Azure (`azure/`), domain MOCs, decision matrices, and exam trap breakdowns (AWS SAA-C03 / SAP-C02 and Azure AZ-305 / AZ-104).
* **Multi-Cloud Translation**: Maintain and reference `[[Decision Matrix - AWS to Azure Service Translation]]` when synthesizing cross-cloud architectures and trade-offs.
* **Inbox Workflow**: When processing `00 - Inbox/`, extract core insights, apply YAML frontmatter/tags, move refined notes to their domain directory (`aws/` or `azure/`), and link in domain MOCs.
* **Professional Portfolio & PDF Engine (`resume/`)**:
  * **Dual-Artifact Workflow**: Semantic Markdown (`Ryan_Bartusek_Resume_2026vX.md`) paired with a compiled vector PDF (`.pdf`). The Markdown is the single source of truth; `render_pdf.py` parses it (no content in the script) and there is no page-length limit.
  * **Automated PDF Engine**: Built via headless Chromium browser using `python3 render_pdf.py`.
  * **Artifact Tracking**: Markdown sources and final `.pdf` files are tracked; `.chrome_profile/` and `resume_preview.html` are strictly gitignored.

### E. Health, Diet & Nutrition (`personal-health`)
* **Evidence-Based Structure**: Organize around macro/micronutrient science, dietary protocols, high-yield recipes, and pantry sourcing.
* **Biometric & Health Privacy**: Personal lab results, DEXA scans, and private medical markers MUST reside strictly in `private/` (gitignored).
* **Recipe Standard**: All recipes include standardized ingredient specs, prep workflows, and estimated macronutrient breakdowns (Protein, Fat, Carbs, Calories).

### F. Multi-Cloud GitOps Deployment Engine (`infra-cloud-deployments`)
* **Repository Boundary (Critical)**: This repo is the **execution plane**; `personal-technology` is the **homelab + workstation plane**. Cloud resources that are provisioned by CI/CD against AWS, Azure, or Cloudflare belong here in `terraform/<provider>/`. On-premises Talos/Kubernetes/UniFi state, `nix-mac`, and the GitHub governance module (`bootstrap/github/`) stay in `personal-technology`. Never duplicate a resource across both repos—pick the plane that owns its lifecycle.
* **Zero Static Credentials Invariant**: All authentication uses **OIDC Workload Identity Federation** (`token.actions.githubusercontent.com`). Never introduce `ARM_CLIENT_SECRET`, AWS access keys, or long-lived passwords into GitHub Secrets. Identity is minted per-job, short-lived, and scoped to the `production` environment subject claim.
* **Account ID Sanitization**: The AWS account ID must never appear in tracked files. The state bucket name embeds it, so `terraform/aws/providers.tf` uses a **partial backend configuration**—`bucket` is omitted and injected at init time (backend blocks cannot interpolate variables, as the backend initializes before variables are evaluated). Locally it comes from a gitignored `backend.hcl`; in CI from the `AWS_TF_STATE_BUCKET` secret.
* **Variables vs. Secrets**: The deciding question is *would this value be unsafe in a public log?*, not *does it grant access?* Actions prints step `with:` inputs and `run:` commands verbatim, and public repositories have public logs. Anything that embeds the AWS account ID (role ARNs, the state bucket) or personal data (emails) is a **secret**. Other OIDC identifiers (Azure client/tenant/subscription IDs, regions, Cloudflare IDs) stay **variables**, which keeps Terraform drift detection. Set `mask-aws-account-id: true` on every `configure-aws-credentials` step. These values are managed by `personal-technology/bootstrap/github`; change them there, never by hand in the GitHub UI. Declare both at repository *and* environment scope: the PR `plan` job declares no `environment:` and therefore cannot read environment-scoped values.
* **Remote State Only**: State is never local. AWS and Cloudflare use an S3 backend with native S3 state locking (`use_lockfile = true`); Azure uses an AzureRM Blob Storage backend. Never commit `*.tfstate`, and never add a local backend for convenience.
* **AWS Resource Naming Convention**: Resources follow `<abbrev>-aws-<product>-<env>-<region-code>-<iteration>` (e.g. `s3-aws-backups-prod-use2-001`), composed in `terraform/aws/locals.tf`. IAM roles follow `role-aws-<purpose>-<env>-admin`. Extend the `locals` block rather than hardcoding names inline.
* **Least-Privilege IAM**: Prefer customer-managed policies scoped to the exact actions required over AWS-managed catch-all policies (see the EKS connector agent policy). Document the *why* for each granted action.
* **Deployment Lifecycle Gates**: `pull_request` runs `fmt -check` → `init` → `validate` → speculative `plan` (state unmutated). `push` to `main` triggers the protected `production` GitHub Environment and runs `apply`. Never bypass the PR plan gate.
* **Provider Cache Hygiene**: `.terraform/` directories hold multi-hundred-megabyte provider binaries. They are gitignored and MUST stay that way, and must never be created inside the Google Drive–synced vault (see §6): run Terraform via `just tf-init|tf-plan|tf <provider>`, which keeps `TF_DATA_DIR` under `~/.terraform-data/infra-cloud-deployments/`. If a stray `terraform/*/.terraform` appears, delete it.

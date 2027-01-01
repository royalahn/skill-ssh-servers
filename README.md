<div align="right">
  🌐 <b>English</b> · <a href="README_ko.md">한국어</a>
</div>

<div align="center">
  <a href="https://github.com/royalahn/skill-ssh-servers">
    <img src="assets/bear.png" alt="skill-ssh-servers Mascot" width="120" />
  </a>

  <br />

  <h1>Skill SSH Servers</h1>

  <p>
    <strong>Safe SSH remote execution for AI coding agents.</strong><br />
    Inspect and manage Linux servers through an isolated shell wrapper—without ever exposing credentials or private keys.
  </p>

  <p>
    <a href="https://github.com/royalahn/skill-ssh-servers/stargazers"><img src="https://img.shields.io/github/stars/royalahn/skill-ssh-servers?style=for-the-badge&logo=github&color=18181b" alt="GitHub Stars" /></a>
    <a href=".agents/skills/ssh-servers/scripts/ssh-exec.sh"><img src="https://img.shields.io/badge/Shell-macOS%20%2F%20Linux-18181b?style=for-the-badge&logo=apple&logoColor=white" alt="Shell macOS / Linux" /></a>
    <a href=".agents/skills/ssh-servers/SKILL.md"><img src="https://img.shields.io/badge/Agent-Skill-4285F4?style=for-the-badge&logo=googlegemini&logoColor=white" alt="Agent Skill" /></a>
    <a href="#-security-design"><img src="https://img.shields.io/badge/SSH-Key_or_Password-34A853?style=for-the-badge&logo=linux&logoColor=white" alt="SSH Auth" /></a>
  </p>

  <p>
    <a href="#-overview"><b>Overview</b></a> &bull;
    <a href="#-quick-setup"><b>Quick Setup</b></a> &bull;
    <a href="#-usage"><b>Usage</b></a> &bull;
    <a href="#-security-design"><b>Security</b></a> &bull;
    <a href="README_ko.md"><b>한국어 문서</b></a>
  </p>
</div>

---

## 🔍 Overview

* **Workspace Rules (`GEMINI.md`)**:
  * Prohibits AI agents from reading `.env`, listing or inspecting the SSH key directory, accessing private keys, or invoking `ssh` directly.
* **Agent Skill (`.agents/skills/ssh-servers/SKILL.md`)**:
  * Guides AI agents to inspect and manage remote Linux servers exclusively through the bundled helper script.
* **Shell Execution Wrapper (`.agents/skills/ssh-servers/scripts/ssh-exec.sh`)**:
  * Resolves target server IPs from `servers.env` and credentials from `.env` without printing values.
  * When `SSH_KEY_PATH` is set, enforces SSH key-only authentication, locks down temporary key permissions (`chmod 400`), and deletes temporary files immediately after execution.
  * When `SSH_KEY_PATH` is empty or unset, falls back to `PASSWORD` authentication via OpenSSH's `SSH_ASKPASS` mechanism without writing the password to disk or exposing it in process arguments.

---

## 🔧 Quick Setup

### Prerequisites
* **macOS** (or Linux) with `bash`
* **OpenSSH Client** (`ssh` available in `PATH`; OpenSSH 8.4+ required for `PASSWORD` fallback via `SSH_ASKPASS_REQUIRE`)
* **SSH private key files (`*.key`)** stored in a local directory outside this repository, **or** an SSH login `PASSWORD` in `.env`

### 1. Create `servers.env` and `.env` from the templates
```bash
cp servers.env.example servers.env
cp .env.example .env
```

### 2. Configure `servers.env` and `.env`
Add your target servers (`SERVER_NAME=<IP_OR_HOST>`) in `servers.env`:

```dotenv
# Servers
SERVER_01=192.0.2.10
SERVER_02=192.0.2.11
```

Add your SSH credentials in `.env`:

```dotenv
# Credentials
USER_NAME=ubuntu
SSH_PORT=22
SSH_KEY_PATH=/path/to/your/ssh-keys
PASSWORD=
```

* If `SSH_KEY_PATH` is set, key-only authentication is used (`PASSWORD` is ignored).
* If `SSH_KEY_PATH` is left empty, `PASSWORD` is used for password authentication.

### 3. Prepare SSH key files (when using `SSH_KEY_PATH`)
Place one matching `*.key` file per server inside `SSH_KEY_PATH`. The script matches filenames (case-insensitively) whose base name ends with the server name using `_` or `-`:
* `SERVER_01.key`
* `server-01.key`
* `ssh-key-server-01.key`

> **Tip:** Never track `servers.env`, `.env`, or private key files in Git. All of them are already excluded in [`.gitignore`](.gitignore).

---

## 🚀 Usage

Run all commands from the repository root in a shell (`bash`/`zsh`):

### List configured servers
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --list
```

### Run a command on all servers
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server all --command "uptime"
```

### Run a command on specific servers (comma-separated)
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server "SERVER_01,SERVER_02" --command "df -h"
```

### Set a custom connection timeout (default: `10` seconds)
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server "SERVER_01" --command "uptime" --timeout 15
```

---

## 🔒 Security Design

* **Key-First Authentication**:
  * When `SSH_KEY_PATH` is configured, enforces `BatchMode=yes`, `PasswordAuthentication=no`, `PubkeyAuthentication=yes`, `IdentitiesOnly=yes`, and `StrictHostKeyChecking=accept-new`.
* **Safe Password Fallback**:
  * When `SSH_KEY_PATH` is empty, authenticates with `PASSWORD` using OpenSSH `SSH_ASKPASS` (`SSH_ASKPASS_REQUIRE=force`, `NumberOfPasswordPrompts=1`). The password is passed only via a per-command environment variable—never written to disk and never exposed in CLI arguments.
* **Isolated Temporary Files**:
  * Temporary key copies (`chmod 400`) and temporary askpass helpers (`chmod 700`) live in a `chmod 700` temp directory that is removed automatically on exit (`trap ... EXIT INT TERM`).
* **Zero Credential Exposure to Agents**:
  * `GEMINI.md` and `SKILL.md` strictly isolate `.env` and the SSH key directory from AI agent access.

---

## 📦 Repository Structure

```text
.
├── .agents/
│   └── skills/
│       └── ssh-servers/
│           ├── SKILL.md
│           └── scripts/
│               ├── ssh-exec.ps1
│               └── ssh-exec.sh
├── assets/
│   └── bear.png
├── .env.example
├── .gitignore
├── GEMINI.md
├── README.md
├── README_ko.md
└── servers.env.example
```

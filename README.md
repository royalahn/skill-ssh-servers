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
    <strong>Safe, key-only SSH remote execution for AI coding agents.</strong><br />
    Inspect and manage Linux servers through an isolated PowerShell wrapper—without ever exposing credentials or private keys.
  </p>

  <p>
    <a href="https://github.com/royalahn/skill-ssh-servers/stargazers"><img src="https://img.shields.io/github/stars/royalahn/skill-ssh-servers?style=for-the-badge&logo=github&color=18181b" alt="GitHub Stars" /></a>
    <a href=".agents/skills/ssh-servers/scripts/ssh-exec.ps1"><img src="https://img.shields.io/badge/PowerShell-Windows-5391FE?style=for-the-badge&logo=powershell&logoColor=white" alt="PowerShell" /></a>
    <a href=".agents/skills/ssh-servers/SKILL.md"><img src="https://img.shields.io/badge/Agent-Skill-4285F4?style=for-the-badge&logo=googlegemini&logoColor=white" alt="Agent Skill" /></a>
    <a href="#-security-design"><img src="https://img.shields.io/badge/SSH-Key_Only-34A853?style=for-the-badge&logo=linux&logoColor=white" alt="SSH Key Only" /></a>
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
* **PowerShell Execution Wrapper (`.agents/skills/ssh-servers/scripts/ssh-exec.ps1`)**:
  * Resolves target server IPs from `servers.env` and credentials from `.env` without printing values, enforces SSH key-only authentication, locks down temporary key permissions, and deletes temporary files immediately after execution.

---

## 🔧 Quick Setup

### Prerequisites
* **Windows** with PowerShell (`pwsh`)
* **OpenSSH Client** (`ssh` available in `PATH`)
* **SSH private key files (`*.key`)** stored in a local directory outside this repository

### 1. Create `servers.env` and `.env` from the templates
```powershell
Copy-Item servers.env.example servers.env
Copy-Item .env.example .env
```

### 2. Configure `servers.env` and `.env`
Add your target servers (`SERVER_NAME=<IP_OR_HOST>`) in `servers.env`:

```dotenv
# Servers
SERVER_01=192.0.2.10
SERVER_02=192.0.2.11
```

Add your SSH credentials and key directory in `.env`:

```dotenv
# Credentials
USER_NAME=ubuntu
SSH_PORT=22
SSH_KEY_PATH=C:\path\to\your\ssh-keys
```

### 3. Prepare SSH key files
Place one matching `*.key` file per server inside `SSH_KEY_PATH`. The script matches filenames (case-insensitively) whose base name ends with the server name using `_` or `-`:
* `SERVER_01.key`
* `server-01.key`
* `ssh-key-server-01.key`

> **Tip:** Never track `servers.env`, `.env`, or private key files in Git. All of them are already excluded in [`.gitignore`](.gitignore).

---

## 🚀 Usage

Run all commands from the repository root with PowerShell (`pwsh`):

### List configured servers
```powershell
& ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -List
```

### Run a command on all servers
```powershell
& ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server all -Command "uptime"
```

### Run a command on specific servers (comma-separated)
```powershell
& ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01,SERVER_02" -Command "df -h"
```

### Set a custom connection timeout (default: `10` seconds)
```powershell
& ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01" -Command "uptime" -Timeout 15
```

---

## 🔒 Security Design

* **Key-Only Authentication**:
  * Enforces `BatchMode=yes`, `PasswordAuthentication=no`, `PubkeyAuthentication=yes`, `IdentitiesOnly=yes`, and `StrictHostKeyChecking=accept-new`.
* **Isolated Temporary Keys**:
  * Copies the matched `*.key` file into a unique temporary directory, restricts NTFS permissions to read-only for the current Windows user via `icacls`, and removes the directory in a `finally` block right after execution.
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
│               └── ssh-exec.ps1
├── assets/
│   └── bear.png
├── .env.example
├── .gitignore
├── GEMINI.md
├── README.md
├── README_ko.md
└── servers.env.example
```

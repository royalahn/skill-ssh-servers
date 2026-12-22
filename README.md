# hugh-servers

**English** | [한국어](README_ko.md)

A workspace configuration and helper toolkit for safely running remote commands on Linux servers using SSH key-only authentication—designed for use with AI coding agents.

## Overview

This repository provides:

- **Workspace rules (`GEMINI.md`)** that prevent AI agents from reading `.env`, inspecting SSH key directories, accessing private keys, or invoking `ssh` directly.
- **An agent skill (`.agents/skills/ssh-servers/SKILL.md`)** instructing AI agents how to inspect and manage remote Linux servers through a safe wrapper script.
- **A PowerShell execution script (`.agents/skills/ssh-servers/scripts/ssh-exec.ps1`)** that parses `.env` without exposing values, enforces SSH key-only authentication, restricts temporary key file permissions, and cleans up temporary copies immediately after execution.

## Repository Structure

```text
.
├── .agents/
│   └── skills/
│       └── ssh-servers/
│           ├── SKILL.md
│           └── scripts/
│               └── ssh-exec.ps1
├── .env.example
├── .gitignore
├── GEMINI.md
├── README.md
└── README_ko.md
```

## Prerequisites

- **Windows** with PowerShell (`pwsh`)
- **OpenSSH Client** (`ssh` available in `PATH`)
- **SSH private key files (`*.key`)** stored in a local directory outside this repository

## Setup

1. **Create `.env` from the template:**

   ```powershell
   Copy-Item .env.example .env
   ```

2. **Configure `.env`:**

   Add your target servers (as `SERVER_NAME=<IPv4_ADDRESS>`) and SSH settings:

   ```dotenv
   # Servers
   SERVER_01=192.0.2.10
   SERVER_02=192.0.2.11

   # Credentials
   USER_NAME=ubuntu
   SSH_PORT=22
   SSH_KEY_PATH=C:\path\to\your\ssh-keys
   ```

3. **Prepare SSH key files:**

   Place one matching `*.key` file per server in `SSH_KEY_PATH`. The script matches key filenames (case-insensitively) whose base name ends with the server name using either `_` or `-` (for example, `SERVER_01.key`, `server-01.key`, or `ssh-key-server-01.key`).

   > **Note:** Never place private keys or `.env` files into Git tracking. Both are ignored by `.gitignore`.

## Usage

Run all commands from the repository root with PowerShell:

1. **List configured servers** (prints server names only):

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -List
   ```

2. **Run a command on all servers:**

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server all -Command "uptime"
   ```

3. **Run a command on specific servers** (comma-separated):

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01,SERVER_02" -Command "df -h"
   ```

4. **Set a custom connection timeout** (default: `10` seconds):

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01" -Command "uptime" -Timeout 15
   ```

## Security Design

- **Key-only authentication:** `ssh-exec.ps1` enforces `BatchMode=yes`, `PasswordAuthentication=no`, `PubkeyAuthentication=yes`, `IdentitiesOnly=yes`, and `StrictHostKeyChecking=accept-new`.
- **Isolated temporary keys:** Before connecting, the matched `*.key` file is copied to a temporary folder, locked down to read-only access for the current Windows user via `icacls`, and deleted in a `finally` block once execution finishes.
- **No credential exposure to agents:** `GEMINI.md` and `SKILL.md` strictly prohibit reading `.env`, listing the SSH key directory, or calling `ssh` directly with raw IPs or credentials.

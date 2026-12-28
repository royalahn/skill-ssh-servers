---
name: ssh-servers
description: >-
  Safely connect to and run commands on Linux servers configured in this
  workspace via SSH key-only authentication. Always use this skill whenever
  the user asks to check, inspect, diagnose, or run commands on any Linux
  server in this workspace (e.g., uptime, logs, disk, docker, services,
  system status, deployments).
---

# SSH Servers

Run remote commands on the workspace's Linux servers through the bundled
PowerShell helper script [ssh-exec.ps1](./scripts/ssh-exec.ps1).

## Security Rules

- **Never** read `.env`, private key files (`*.key`), or any other files inside
  the SSH key directory (such as password scripts or archives).
- **Never** invoke `ssh` directly with hardcoded IPs, ports, passwords, or key
  paths.
- Always delegate connection setup, `servers.env` (server hosts/IPs) and `.env`
  (credentials) parsing, and key handling to `ssh-exec.ps1`. The script enforces
  key-only authentication (`BatchMode=yes`, `PasswordAuthentication=no`,
  `IdentitiesOnly=yes`), restricts permissions on temporary key copies, and
  deletes them immediately after execution.

## Usage

Run all commands from the workspace root with PowerShell (`pwsh`):

1. **List available servers** (reads `servers.env` and returns server names only):
   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -List
   ```

2. **Run a command on all servers**:
   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server all -Command "uptime"
   ```

3. **Run a command on one or more specific servers** (comma-separated):
   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01,SERVER_02" -Command "df -h"
   ```

4. **Adjust connection timeout** (default: 10 seconds):
   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01" -Command "uptime" -Timeout 15
   ```

## Validation & Safety

- Before running mutating commands on remote servers (service restarts, config
  edits, deletions), confirm intent with the user unless explicitly requested.
- Verify that the script exits with code `0` and check each `=== <SERVER> ===`
  section in the output.
- If a connection fails, report the error returned by the script without
  opening `.env` or inspecting the SSH key directory.

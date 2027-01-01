---
name: ssh-servers
description: >-
  Safely connect to and run commands on Linux servers configured in this
  workspace via SSH (key-only when SSH_KEY_PATH is set, or PASSWORD fallback).
  Always use this skill whenever the user asks to check, inspect, diagnose, or
  run commands on any Linux server in this workspace (e.g., uptime, logs, disk,
  docker, services, system status, deployments).
---

# SSH Servers

Run remote commands on the workspace's Linux servers through the bundled
shell helper script [ssh-exec.sh](./scripts/ssh-exec.sh).

## Security Rules

- **Never** read `.env`, private key files (`*.key`), or any other files inside
  the SSH key directory (such as password scripts or archives).
- **Never** invoke `ssh` directly with hardcoded IPs, ports, passwords, or key
  paths.
- Always delegate connection setup, `servers.env` (server hosts/IPs) and `.env`
  (credentials) parsing, and authentication handling to `ssh-exec.sh`:
  - When `SSH_KEY_PATH` is configured in `.env`, the script enforces key-only
    authentication (`BatchMode=yes`, `PasswordAuthentication=no`,
    `IdentitiesOnly=yes`), restricts permissions on temporary key copies
    (`chmod 400`), and deletes them immediately after execution.
  - When `SSH_KEY_PATH` is empty or unset, the script falls back to `PASSWORD`
    from `.env` via an isolated temporary `SSH_ASKPASS` helper (without writing
    the password to disk or exposing it on the command line) and cleans up the
    temporary directory immediately after execution.

## Usage

Run all commands from the workspace root in a shell (`bash`/`zsh`):

1. **List available servers** (reads `servers.env` and returns server names only):
   ```bash
   ./.agents/skills/ssh-servers/scripts/ssh-exec.sh --list
   ```

2. **Run a command on all servers**:
   ```bash
   ./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server all --command "uptime"
   ```

3. **Run a command on one or more specific servers** (comma-separated):
   ```bash
   ./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server "SERVER_01,SERVER_02" --command "df -h"
   ```

4. **Adjust connection timeout** (default: 10 seconds):
   ```bash
   ./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server "SERVER_01" --command "uptime" --timeout 15
   ```

## Validation & Safety

- Before running mutating commands on remote servers (service restarts, config
  edits, deletions), confirm intent with the user unless explicitly requested.
- Verify that the script exits with code `0` and check each `=== <SERVER> ===`
  section in the output.
- If a connection fails, report the error returned by the script without
  opening `.env` or inspecting the SSH key directory.

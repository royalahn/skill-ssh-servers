# Workspace Rules

## Environment & Credential Protection

- **NEVER** read, open, print, or inspect `.env` under any circumstances (regardless of the task or tool used).

## Linux Server Access

- Whenever connecting to or running commands on Linux servers in this workspace, ALWAYS load and use the `ssh-servers` skill (`.agents/skills/ssh-servers/SKILL.md`) via `.agents/skills/ssh-servers/scripts/ssh-exec.ps1`.
- Do NOT directly read `.env`, list or inspect the SSH key directory, read private keys, or inspect any other credential files.
- Do NOT invoke `ssh` directly; always use the `ssh-servers` helper script so key-only authentication and temporary key cleanup are enforced.

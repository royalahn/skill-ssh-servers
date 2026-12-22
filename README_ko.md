# hugh-servers

[English](README.md) | **한국어**

SSH 키 전용 인증을 사용하여 Linux 서버에서 원격 명령을 안전하게 실행할 수 있도록 구성된 워크스페이스 설정 및 헬퍼 도구 모음입니다. AI 코딩 에이전트와 함께 사용하도록 설계되었습니다.

## 개요

이 저장소는 다음 구성 요소를 제공합니다.

- **워크스페이스 규칙 (`GEMINI.md`)**: AI 에이전트가 `.env` 파일을 읽거나, SSH 키 디렉터리를 조회하거나, 개인 키에 접근하거나, `ssh`를 직접 호출하지 못하도록 제한합니다.
- **에이전트 스킬 (`.agents/skills/ssh-servers/SKILL.md`)**: AI 에이전트가 안전한 래퍼 스크립트를 통해 원격 Linux 서버를 점검하고 관리하는 방법을 안내합니다.
- **PowerShell 실행 스크립트 (`.agents/skills/ssh-servers/scripts/ssh-exec.ps1`)**: 값을 노출하지 않고 `.env`를 파싱하며, SSH 키 전용 인증을 강제하고, 임시 키 파일의 권한을 제한한 뒤 실행 직후 즉시 삭제합니다.

## 저장소 구조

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

## 사전 요구 사항

- PowerShell(`pwsh`)이 설치된 **Windows** 환경
- **OpenSSH 클라이언트** (`PATH`에서 `ssh` 명령 사용 가능)
- 이 저장소 외부의 로컬 디렉터리에 저장된 **SSH 개인 키 파일 (`*.key`)**

## 설정 방법

1. **템플릿으로 `.env` 파일 생성:**

   ```powershell
   Copy-Item .env.example .env
   ```

2. **`.env` 파일 작성:**

   대상 서버(`SERVER_NAME=<IPv4_ADDRESS>` 형식)와 SSH 접속 설정을 입력합니다.

   ```dotenv
   # Servers
   SERVER_01=192.0.2.10
   SERVER_02=192.0.2.11

   # Credentials
   USER_NAME=ubuntu
   SSH_PORT=22
   SSH_KEY_PATH=C:\path\to\your\ssh-keys
   ```

3. **SSH 키 파일 준비:**

   `SSH_KEY_PATH`로 지정한 디렉터리에 서버별 `*.key` 파일을 하나씩 배치합니다. 스크립트는 대소문자를 구분하지 않고 파일 이름(확장자 제외)이 `_` 또는 `-`로 구분된 서버 이름으로 끝나는 키 파일을 찾습니다(예: `SERVER_01.key`, `server-01.key`, `ssh-key-server-01.key`).

   > **주의:** 개인 키 파일과 `.env` 파일은 절대 Git에 포함하지 마세요. 두 항목 모두 `.gitignore`에 의해 제외됩니다.

## 사용 방법

저장소 루트 디렉터리에서 PowerShell로 실행합니다.

1. **설정된 서버 목록 조회** (서버 이름만 출력):

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -List
   ```

2. **모든 서버에서 명령 실행:**

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server all -Command "uptime"
   ```

3. **특정 서버에서만 명령 실행** (쉼표로 구분):

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01,SERVER_02" -Command "df -h"
   ```

4. **연결 타임아웃 지정** (기본값: `10`초):

   ```powershell
   & ".agents\skills\ssh-servers\scripts\ssh-exec.ps1" -Server "SERVER_01" -Command "uptime" -Timeout 15
   ```

## 보안 설계

- **키 전용 인증 강제:** `ssh-exec.ps1`는 `BatchMode=yes`, `PasswordAuthentication=no`, `PubkeyAuthentication=yes`, `IdentitiesOnly=yes`, `StrictHostKeyChecking=accept-new` 옵션을 적용합니다.
- **임시 키 격리 및 정리:** 접속 전 일치하는 `*.key` 파일을 임시 디렉터리로 복사하고 `icacls`로 현재 Windows 사용자에게만 읽기 전용 권한을 부여한 뒤, 실행이 끝나면 `finally` 블록에서 즉시 삭제합니다.
- **에이전트의 자격 증명 접근 차단:** `GEMINI.md`와 `SKILL.md`는 `.env` 읽기, SSH 키 디렉터리 조회, IP나 자격 증명을 포함한 직접적인 `ssh` 호출을 엄격히 금지합니다.

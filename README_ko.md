<div align="right">
  🌐 <a href="README.md">English</a> · <b>한국어</b>
</div>

<div align="center">
  <a href="https://github.com/royalahn/skill-ssh-servers">
    <img src="assets/bear.png" alt="skill-ssh-servers Mascot" width="120" />
  </a>

  <br />

  <h1>Skill SSH Servers</h1>

  <p>
    <strong>AI 코딩 에이전트를 위한 안전한 SSH 원격 실행 도구.</strong><br />
    자격 증명이나 개인 키를 노출하지 않고 격리된 셸 래퍼를 통해 Linux 서버를 점검하고 관리합니다.
  </p>

  <p>
    <a href="https://github.com/royalahn/skill-ssh-servers/stargazers"><img src="https://img.shields.io/github/stars/royalahn/skill-ssh-servers?style=for-the-badge&logo=github&color=18181b" alt="GitHub Stars" /></a>
    <a href=".agents/skills/ssh-servers/scripts/ssh-exec.sh"><img src="https://img.shields.io/badge/Shell-macOS%20%2F%20Linux-18181b?style=for-the-badge&logo=apple&logoColor=white" alt="Shell macOS / Linux" /></a>
    <a href=".agents/skills/ssh-servers/SKILL.md"><img src="https://img.shields.io/badge/Agent-Skill-4285F4?style=for-the-badge&logo=googlegemini&logoColor=white" alt="Agent Skill" /></a>
    <a href="#-보안-설계-security-design"><img src="https://img.shields.io/badge/SSH-Key_or_Password-34A853?style=for-the-badge&logo=linux&logoColor=white" alt="SSH Auth" /></a>
  </p>

  <p>
    <a href="#-개요-overview"><b>개요</b></a> &bull;
    <a href="#-빠른-설정-quick-setup"><b>빠른 설정</b></a> &bull;
    <a href="#-사용법-usage"><b>사용법</b></a> &bull;
    <a href="#-보안-설계-security-design"><b>보안 설계</b></a> &bull;
    <a href="README.md"><b>English</b></a>
  </p>
</div>

---

## 🔍 개요 (Overview)

* **워크스페이스 규칙 (`GEMINI.md`)**:
  * AI 에이전트가 `.env`를 읽거나, SSH 키 디렉터리를 조회하거나, 개인 키에 접근하거나, `ssh`를 직접 호출하지 못하도록 차단합니다.
* **에이전트 스킬 (`.agents/skills/ssh-servers/SKILL.md`)**:
  * AI 에이전트가 내장된 헬퍼 스크립트만을 사용해 원격 Linux 서버를 점검하고 관리하도록 안내합니다.
* **셸 실행 래퍼 (`.agents/skills/ssh-servers/scripts/ssh-exec.sh`)**:
  * 값을 출력하지 않고 `servers.env`에서 서버 IP를, `.env`에서 자격 증명을 읽어옵니다.
  * `SSH_KEY_PATH`가 설정된 경우 SSH 키 전용 인증을 강제하고 임시 키 파일 권한을 제한(`chmod 400`)한 뒤 실행 직후 즉시 삭제합니다.
  * `SSH_KEY_PATH`가 비어 있는 경우 `.env`의 `PASSWORD`를 사용해 OpenSSH `SSH_ASKPASS` 방식으로 접속하며, 비밀번호를 디스크나 명령줄 인자에 노출하지 않습니다.

---

## 🔧 빠른 설정 (Quick Setup)

### 사전 요구 사항
* `bash`를 사용할 수 있는 **macOS** (또는 Linux) 환경
* **OpenSSH 클라이언트** (`PATH`에서 `ssh` 명령 사용 가능; `PASSWORD` 폴백은 OpenSSH 8.4+ 필요)
* 이 저장소 외부의 로컬 디렉터리에 저장된 **SSH 개인 키 파일 (`*.key`)** 또는 `.env`의 `PASSWORD`

### 1. 템플릿으로 `servers.env`와 `.env` 생성
```bash
cp servers.env.example servers.env
cp .env.example .env
```

### 2. `servers.env` 및 `.env` 파일 설정
`servers.env`에 대상 서버(`SERVER_NAME=<IP_OR_HOST>` 형식)를 입력합니다.

```dotenv
# Servers
SERVER_01=192.0.2.10
SERVER_02=192.0.2.11
```

`.env`에 SSH 접속 자격 증명을 입력합니다.

```dotenv
# Credentials
USER_NAME=ubuntu
SSH_PORT=22
SSH_KEY_PATH=/path/to/your/ssh-keys
PASSWORD=
```

* `SSH_KEY_PATH`가 설정되어 있으면 키 전용 인증이 사용됩니다(`PASSWORD`는 무시).
* `SSH_KEY_PATH`가 비어 있으면 `PASSWORD`를 사용해 비밀번호 인증으로 접속합니다.

### 3. SSH 키 파일 준비 (`SSH_KEY_PATH` 사용 시)
`SSH_KEY_PATH`로 지정한 디렉터리에 서버별 `*.key` 파일을 하나씩 배치합니다. 스크립트는 대소문자를 구분하지 않고 파일명(확장자 제외)이 `_` 또는 `-`로 구분된 서버 이름으로 끝나는 키 파일을 찾습니다.
* `SERVER_01.key`
* `server-01.key`
* `ssh-key-server-01.key`

> **Tip:** `servers.env`, `.env` 및 개인 키 파일은 절대 Git에 포함하지 마세요. 모두 [`.gitignore`](.gitignore)에서 제외되도록 설정되어 있습니다.

---

## 🚀 사용법 (Usage)

저장소 루트 디렉터리에서 셸(`bash`/`zsh`)로 실행합니다.

### 설정된 서버 목록 조회
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --list
```

### 모든 서버에서 명령 실행
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server all --command "uptime"
```

### 특정 서버에서만 명령 실행 (쉼표로 구분)
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server "SERVER_01,SERVER_02" --command "df -h"
```

### 연결 타임아웃 지정 (기본값: `10`초)
```bash
./.agents/skills/ssh-servers/scripts/ssh-exec.sh --server "SERVER_01" --command "uptime" --timeout 15
```

---

## 🔒 보안 설계 (Security Design)

* **키 우선 인증**:
  * `SSH_KEY_PATH`가 설정된 경우 `BatchMode=yes`, `PasswordAuthentication=no`, `PubkeyAuthentication=yes`, `IdentitiesOnly=yes`, `StrictHostKeyChecking=accept-new` 옵션을 적용합니다.
* **안전한 비밀번호 폴백**:
  * `SSH_KEY_PATH`가 없는 경우 OpenSSH `SSH_ASKPASS` (`SSH_ASKPASS_REQUIRE=force`, `NumberOfPasswordPrompts=1`)를 통해 `PASSWORD`로 인증합니다. 비밀번호는 단일 `ssh` 호출의 환경 변수로만 전달되며 디스크에 기록되거나 CLI 인자에 노출되지 않습니다.
* **임시 파일 격리 및 정리**:
  * 임시 키 복사본(`chmod 400`)과 임시 askpass 헬퍼(`chmod 700`)는 `chmod 700` 임시 디렉터리에 생성되며 종료 시(`trap ... EXIT INT TERM`) 즉시 삭제됩니다.
* **에이전트 자격 증명 접근 차단**:
  * `GEMINI.md`와 `SKILL.md`를 통해 AI 에이전트의 `.env` 및 SSH 키 디렉터리 접근을 원천 차단합니다.

---

## 📦 저장소 구조 (Repository Structure)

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

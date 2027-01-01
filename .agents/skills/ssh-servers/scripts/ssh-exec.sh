#!/usr/bin/env bash
# Safely execute commands on Linux servers configured in servers.env using
# credentials from .env without exposing secrets.
# Uses SSH key-only authentication when SSH_KEY_PATH is set, or falls back
# to PASSWORD authentication when SSH_KEY_PATH is unset/empty.

set -euo pipefail

usage() {
    cat <<'EOF'
Usage:
  ssh-exec.sh --list
  ssh-exec.sh [--server <all|NAME1,NAME2>] --command <cmd> [--timeout <sec>]

Options:
  -l, --list               List configured server names from servers.env
  -s, --server <servers>   Target server(s), comma-separated or "all" (default: all)
  -c, --command <cmd>      Remote command to execute
  -t, --timeout <seconds>  SSH connection timeout in seconds (default: 10)
  -h, --help               Show this help message
EOF
}

trim() {
    local s="$1"
    # Strip trailing CR (for CRLF files)
    s="${s%$'\r'}"
    # Trim leading whitespace
    s="${s#"${s%%[![:space:]]*}"}"
    # Trim trailing whitespace
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

to_lower() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

strip_quotes() {
    local v="$1"
    local len=${#v}
    if (( len >= 2 )); then
        local first="${v:0:1}"
        local last="${v:len-1:1}"
        if [[ "$first" == '"' && "$last" == '"' ]] || [[ "$first" == "'" && "$last" == "'" ]]; then
            v="${v:1:len-2}"
        fi
    fi
    printf '%s' "$v"
}

expand_tilde() {
    local p="$1"
    case "$p" in
        "~")   printf '%s' "$HOME" ;;
        "~/"*) printf '%s/%s' "$HOME" "${p#~/}" ;;
        *)     printf '%s' "$p" ;;
    esac
}

# Parse CLI arguments
SERVER="all"
COMMAND=""
LIST=0
TIMEOUT="10"

while (( $# > 0 )); do
    case "$1" in
        -l|--list)
            LIST=1
            shift
            ;;
        -s|--server)
            if (( $# < 2 )); then
                echo "Error: Missing value for $1" >&2
                exit 1
            fi
            SERVER="$2"
            shift 2
            ;;
        -c|--command)
            if (( $# < 2 )); then
                echo "Error: Missing value for $1" >&2
                exit 1
            fi
            COMMAND="$2"
            shift 2
            ;;
        -t|--timeout)
            if (( $# < 2 )); then
                echo "Error: Missing value for $1" >&2
                exit 1
            fi
            TIMEOUT="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Error: Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

if ! [[ "$TIMEOUT" =~ ^[1-9][0-9]*$ ]]; then
    echo "Error: Timeout must be a positive integer." >&2
    exit 1
fi

# Locate workspace servers.env and .env relative to .agents/skills/ssh-servers/scripts/
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
SERVERS_FILE="$WORKSPACE_ROOT/servers.env"
ENV_FILE="$WORKSPACE_ROOT/.env"

if [[ ! -f "$SERVERS_FILE" ]]; then
    echo "Error: Servers file not found: $SERVERS_FILE" >&2
    exit 1
fi

# Parse servers.env without printing any values (Bash 3.2 compatible parallel arrays)
SERVER_NAMES=()
SERVER_HOSTS=()

set_server_entry() {
    local k="$1"
    local v="$2"
    local i
    for (( i = 0; i < ${#SERVER_NAMES[@]}; i++ )); do
        if [[ "${SERVER_NAMES[$i]}" == "$k" ]]; then
            SERVER_HOSTS[$i]="$v"
            return
        fi
    done
    SERVER_NAMES+=("$k")
    SERVER_HOSTS+=("$v")
}

while IFS= read -r raw_line || [[ -n "$raw_line" ]]; do
    line="$(trim "$raw_line")"
    [[ -z "$line" || "${line:0:1}" == "#" ]] && continue
    [[ "$line" != *"="* ]] && continue

    key="$(trim "${line%%=*}")"
    val="$(strip_quotes "$(trim "${line#*=}")")"
    [[ -z "$key" || -z "$val" ]] && continue

    set_server_entry "$key" "$val"
done < "$SERVERS_FILE"

if (( ${#SERVER_NAMES[@]} == 0 )); then
    echo "Error: No servers found in servers.env." >&2
    exit 1
fi

if (( LIST == 1 )); then
    for name in "${SERVER_NAMES[@]}"; do
        printf '%s\n' "$name"
    done
    exit 0
fi

if [[ -z "$(trim "$COMMAND")" ]]; then
    echo "Error: Specify --command <cmd> or use --list." >&2
    exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
    echo "Error: Environment file not found: $ENV_FILE" >&2
    exit 1
fi

# Parse .env without printing any values
USER_NAME=""
SSH_PORT=""
SSH_KEY_PATH=""
PASSWORD=""

while IFS= read -r raw_line || [[ -n "$raw_line" ]]; do
    line="$(trim "$raw_line")"
    [[ -z "$line" || "${line:0:1}" == "#" ]] && continue
    [[ "$line" != *"="* ]] && continue

    key="$(trim "${line%%=*}")"
    val="$(strip_quotes "$(trim "${line#*=}")")"

    case "$key" in
        USER_NAME)    USER_NAME="$val" ;;
        SSH_PORT)     SSH_PORT="$val" ;;
        SSH_KEY_PATH) SSH_KEY_PATH="$val" ;;
        PASSWORD)     PASSWORD="$val" ;;
    esac
done < "$ENV_FILE"

if [[ -z "$USER_NAME" ]]; then
    echo "Error: Missing required setting in .env: USER_NAME" >&2
    exit 1
fi

if [[ -z "$SSH_PORT" ]]; then
    echo "Error: Missing required setting in .env: SSH_PORT" >&2
    exit 1
fi

if ! [[ "$SSH_PORT" =~ ^[1-9][0-9]*$ ]]; then
    echo "Error: Invalid SSH_PORT in .env." >&2
    exit 1
fi

# Determine authentication mode: SSH_KEY_PATH takes precedence; fall back to PASSWORD
AUTH_MODE=""
KEY_DIR=""
if [[ -n "$SSH_KEY_PATH" ]]; then
    AUTH_MODE="key"
    KEY_DIR="$(expand_tilde "$SSH_KEY_PATH")"
    if [[ ! -d "$KEY_DIR" ]]; then
        echo "Error: SSH key directory not found." >&2
        exit 1
    fi
elif [[ -n "$PASSWORD" ]]; then
    AUTH_MODE="password"
else
    echo "Error: Missing authentication setting in .env: set SSH_KEY_PATH or PASSWORD." >&2
    exit 1
fi

# Resolve target servers
TARGET_INDICES=()
server_lower="$(to_lower "$(trim "$SERVER")")"

if [[ "$server_lower" == "all" ]]; then
    for (( i = 0; i < ${#SERVER_NAMES[@]}; i++ )); do
        TARGET_INDICES+=("$i")
    done
else
    IFS=',' read -r -a requested_servers <<< "$SERVER"
    for req in "${requested_servers[@]}"; do
        req_trimmed="$(trim "$req")"
        [[ -z "$req_trimmed" ]] && continue
        req_lower="$(to_lower "$req_trimmed")"
        matched_idx=-1
        for (( i = 0; i < ${#SERVER_NAMES[@]}; i++ )); do
            if [[ "$(to_lower "${SERVER_NAMES[$i]}")" == "$req_lower" ]]; then
                matched_idx=$i
                break
            fi
        done
        if (( matched_idx < 0 )); then
            avail="$(printf ', %s' "${SERVER_NAMES[@]}")"
            avail="${avail#, }"
            echo "Error: Unknown server '$req_trimmed'. Available: $avail" >&2
            exit 1
        fi
        TARGET_INDICES+=("$matched_idx")
    done
fi

if (( ${#TARGET_INDICES[@]} == 0 )); then
    echo "Error: No target servers specified." >&2
    exit 1
fi

# Match only *.key files for each target server (never inspect or list other files)
resolve_server_key() {
    local server_name="$1"
    local directory="$2"
    local name_lower dashed_lower
    name_lower="$(to_lower "$server_name")"
    dashed_lower="$(to_lower "${server_name//_/-}")"

    local match_path=""
    local match_count=0
    local f fname fname_lower base_lower

    for f in "$directory"/*; do
        [[ -f "$f" ]] || continue
        fname="$(basename "$f")"
        fname_lower="$(to_lower "$fname")"
        [[ "$fname_lower" == *.key ]] || continue

        base_lower="${fname_lower%.key}"
        if [[ "$base_lower" == "$name_lower" ]] \
            || [[ "$base_lower" == *"_$name_lower" ]] \
            || [[ "$base_lower" == *"-$name_lower" ]] \
            || [[ "$base_lower" == "$dashed_lower" ]] \
            || [[ "$base_lower" == *"_$dashed_lower" ]] \
            || [[ "$base_lower" == *"-$dashed_lower" ]]; then
            match_path="$f"
            match_count=$(( match_count + 1 ))
        fi
    done

    if (( match_count != 1 )); then
        echo "Error: Expected exactly 1 .key file matching '$server_name', found $match_count." >&2
        return 1
    fi

    printf '%s' "$match_path"
}

# Create isolated temporary directory with strict permissions and guaranteed cleanup
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/agy-ssh.XXXXXX")"
chmod 700 "$TMP_DIR"

cleanup() {
    if [[ -n "${TMP_DIR:-}" && -d "$TMP_DIR" ]]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT INT TERM

ASKPASS_SCRIPT=""
if [[ "$AUTH_MODE" == "password" ]]; then
    ASKPASS_SCRIPT="$TMP_DIR/askpass.sh"
    cat <<'EOF' > "$ASKPASS_SCRIPT"
#!/bin/sh
printf '%s\n' "$AGY_SSH_PASSWORD"
EOF
    chmod 700 "$ASKPASS_SCRIPT"
fi

has_error=0

for idx in "${TARGET_INDICES[@]}"; do
    name="${SERVER_NAMES[$idx]}"
    ip="${SERVER_HOSTS[$idx]}"

    if [[ "$AUTH_MODE" == "key" ]]; then
        src_key="$(resolve_server_key "$name" "$KEY_DIR")"
        tmp_key="$TMP_DIR/${name}.key"
        cp -- "$src_key" "$tmp_key"
        chmod 400 "$tmp_key"

        printf '=== %s ===\n' "$name"
        if ! ssh \
            -n \
            -p "$SSH_PORT" \
            -i "$tmp_key" \
            -o IdentitiesOnly=yes \
            -o BatchMode=yes \
            -o PasswordAuthentication=no \
            -o PubkeyAuthentication=yes \
            -o ConnectTimeout="$TIMEOUT" \
            -o StrictHostKeyChecking=accept-new \
            -- "${USER_NAME}@${ip}" \
            "$COMMAND" 2>&1; then
            has_error=1
        fi
    else
        printf '=== %s ===\n' "$name"
        if ! AGY_SSH_PASSWORD="$PASSWORD" \
            SSH_ASKPASS="$ASKPASS_SCRIPT" \
            SSH_ASKPASS_REQUIRE=force \
            DISPLAY=none \
            ssh \
            -n \
            -p "$SSH_PORT" \
            -o BatchMode=no \
            -o PubkeyAuthentication=no \
            -o PreferredAuthentications=password,keyboard-interactive \
            -o PasswordAuthentication=yes \
            -o KbdInteractiveAuthentication=yes \
            -o NumberOfPasswordPrompts=1 \
            -o ConnectTimeout="$TIMEOUT" \
            -o StrictHostKeyChecking=accept-new \
            -- "${USER_NAME}@${ip}" \
            "$COMMAND" </dev/null 2>&1; then
            has_error=1
        fi
    fi
done

if (( has_error != 0 )); then
    exit 1
fi

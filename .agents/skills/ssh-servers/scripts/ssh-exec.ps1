<#
.SYNOPSIS
  Safely execute commands on Linux servers configured in servers.env using
  credentials from .env and SSH key-only authentication without exposing secrets.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$Server = "all",

    [Parameter()]
    [string]$Command,

    [Parameter()]
    [switch]$List,

    [Parameter()]
    [int]$Timeout = 10
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Read-EnvFile([string]$Path) {
    $map = [ordered]@{}
    foreach ($rawLine in (Get-Content -LiteralPath $Path)) {
        $line = $rawLine.Trim()
        if (-not $line -or $line.StartsWith("#")) { continue }
        $idx = $line.IndexOf("=")
        if ($idx -lt 1) { continue }

        $key = $line.Substring(0, $idx).Trim()
        $val = $line.Substring($idx + 1).Trim()
        if ($val.Length -ge 2 -and (
            ($val.StartsWith('"') -and $val.EndsWith('"')) -or
            ($val.StartsWith("'") -and $val.EndsWith("'"))
        )) {
            $val = $val.Substring(1, $val.Length - 2)
        }
        $map[$key] = $val
    }
    return $map
}

# Locate workspace servers.env and .env relative to .agents/skills/ssh-servers/scripts/
$workspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..\..")).Path
$serversFile   = Join-Path $workspaceRoot "servers.env"
$envFile       = Join-Path $workspaceRoot ".env"

if (-not (Test-Path -LiteralPath $serversFile)) {
    Write-Error "Servers file not found: $serversFile"
    exit 1
}

# Parse servers.env without printing any values
$servers = [ordered]@{}
foreach ($entry in (Read-EnvFile -Path $serversFile).GetEnumerator()) {
    if (-not [string]::IsNullOrWhiteSpace($entry.Value)) {
        $servers[$entry.Key] = $entry.Value
    }
}

if ($servers.Count -eq 0) {
    Write-Error "No servers found in servers.env."
    exit 1
}

if ($List) {
    $servers.Keys | ForEach-Object { Write-Output $_ }
    exit 0
}

if ([string]::IsNullOrWhiteSpace($Command)) {
    Write-Error "Specify -Command <cmd> or use -List."
    exit 1
}

if (-not (Test-Path -LiteralPath $envFile)) {
    Write-Error "Environment file not found: $envFile"
    exit 1
}

# Parse .env without printing any values
$config = @{}
foreach ($entry in (Read-EnvFile -Path $envFile).GetEnumerator()) {
    if ($entry.Key -in @("USER_NAME", "SSH_PORT", "SSH_KEY_PATH")) {
        $config[$entry.Key] = $entry.Value
    }
}

foreach ($required in @("USER_NAME", "SSH_PORT", "SSH_KEY_PATH")) {
    if (-not $config.ContainsKey($required) -or [string]::IsNullOrWhiteSpace($config[$required])) {
        Write-Error "Missing required setting in .env: $required"
        exit 1
    }
}

$userName = $config["USER_NAME"]
$sshPort  = $config["SSH_PORT"]
$keyDir   = $config["SSH_KEY_PATH"]

if (-not (Test-Path -LiteralPath $keyDir -PathType Container)) {
    Write-Error "SSH key directory not found."
    exit 1
}

# Resolve target servers
$targets = @()
if ($Server -ieq "all") {
    $targets = @($servers.Keys)
} else {
    foreach ($req in ($Server -split ",")) {
        $name = $req.Trim()
        if (-not $name) { continue }
        $matched = $servers.Keys | Where-Object { $_ -ieq $name } | Select-Object -First 1
        if (-not $matched) {
            Write-Error "Unknown server '$name'. Available: $($servers.Keys -join ', ')"
            exit 1
        }
        $targets += $matched
    }
}

# Match only *.key files for each target server (never inspect other files)
function Resolve-ServerKey([string]$serverName, [string]$directory) {
    $dashed = $serverName -replace "_", "-"
    $candidates = @(Get-ChildItem -LiteralPath $directory -Filter "*.key" -File | Where-Object {
        $_.BaseName -imatch "(^|[_-])$([regex]::Escape($dashed))$" -or
        $_.BaseName -imatch "(^|[_-])$([regex]::Escape($serverName))$"
    })

    if ($candidates.Count -ne 1) {
        throw "Expected exactly 1 .key file matching '$serverName', found $($candidates.Count)."
    }
    return $candidates[0].FullName
}

$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("agy-ssh-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

$hasError = $false
try {
    foreach ($name in $targets) {
        $ip = $servers[$name]
        $srcKey = Resolve-ServerKey -serverName $name -directory $keyDir
        $tmpKey = Join-Path $tmpDir "$name.key"

        Copy-Item -LiteralPath $srcKey -Destination $tmpKey -Force
        & icacls $tmpKey /inheritance:r /grant:r "${currentUser}:(R)" | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to restrict permissions on temporary key for '$name'."
        }

        Write-Output "=== $name ==="
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            & ssh `
                -p $sshPort `
                -i $tmpKey `
                -o IdentitiesOnly=yes `
                -o BatchMode=yes `
                -o PasswordAuthentication=no `
                -o PubkeyAuthentication=yes `
                -o ConnectTimeout=$Timeout `
                -o StrictHostKeyChecking=accept-new `
                "${userName}@${ip}" `
                $Command 2>&1 | ForEach-Object { "$_" }
            if ($LASTEXITCODE -ne 0) {
                $hasError = $true
            }
        } finally {
            $ErrorActionPreference = $prevEap
        }
    }
} finally {
    if (Test-Path -LiteralPath $tmpDir) {
        & icacls $tmpDir /grant "${currentUser}:(F)" /T | Out-Null
        Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($hasError) {
    exit 1
}

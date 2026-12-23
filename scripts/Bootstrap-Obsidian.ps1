#Requires -Version 5.1
param (
    [Parameter(Mandatory=$true)]
    [string]$ZipUrl,

    [Parameter(Mandatory=$true)]
    [string]$VaultDir,

    [Parameter(Mandatory=$false)]
    [string]$Username
)

$ErrorActionPreference = "Stop"

# Ensure TLS 1.2 (and 1.3 if available on the OS) for HTTPS WebDAV connections in PS 5.1
$TlsProtocols = [Net.SecurityProtocolType]::Tls12
if ([Enum]::GetNames([Net.SecurityProtocolType]) -contains 'Tls13') {
    $TlsProtocols = $TlsProtocols -bor [Net.SecurityProtocolType]::Tls13
}
[Net.ServicePointManager]::SecurityProtocol = $TlsProtocols

# Load .NET compression assembly with UTF-8 support
Add-Type -AssemblyName System.IO.Compression.FileSystem

$TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("obsidian-bootstrap-" + [System.Guid]::NewGuid().ToString())
$ZipFile = Join-Path $TempDir "template.zip"
$ExtractDir = Join-Path $TempDir "extracted"

try {
    New-Item -ItemType Directory -Path $TempDir -Force | Out-Null
    New-Item -ItemType Directory -Path $ExtractDir -Force | Out-Null

    Write-Host "Downloading template from $ZipUrl..."
    $Headers = @{}
    if ($Username) {
        $SecurePass = Read-Host -Prompt "Enter WebDAV password for $Username" -AsSecureString
        $BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecurePass)
        try {
            $PlainPass = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
            # Use UTF-8 encoding for credentials to support non-ASCII characters
            $Pair = "${Username}:${PlainPass}"
            $EncodedCreds = [System.Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($Pair))
            $Headers["Authorization"] = "Basic $EncodedCreds"
        }
        finally {
            [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)
        }
    }

    Invoke-WebRequest -Uri $ZipUrl -Headers $Headers -OutFile $ZipFile -UseBasicParsing

    # Extract using UTF-8 filename encoding
    [System.IO.Compression.ZipFile]::ExtractToDirectory($ZipFile, $ExtractDir, [System.Text.Encoding]::UTF8)

    # Handle zip archives that either wrap files in a .obsidian/ folder or place them at root
    $NestedObsidian = Join-Path $ExtractDir ".obsidian"
    if (Test-Path -Path $NestedObsidian -PathType Container) {
        $SourceDir = $NestedObsidian
    } else {
        $SourceDir = $ExtractDir
    }

    $TargetObsidian = Join-Path $VaultDir ".obsidian"
    New-Item -ItemType Directory -Path $TargetObsidian -Force | Out-Null

    # Robocopy preserves UTF-8 filenames natively; exit codes 0-7 indicate success
    & robocopy.exe $SourceDir $TargetObsidian /E /XF "workspace.json" "workspace-mobile.json" ".gitignore" /XD ".git" | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "Robocopy failed with exit code $LASTEXITCODE"
    }

    # Ensure personal remotely-save credentials are never overwritten
    $RemotelySaveData = Join-Path $TargetObsidian "plugins\remotely-save\data.json"
    if (Test-Path -Path $RemotelySaveData) {
        Remove-Item -Path $RemotelySaveData -Force
    }

    Write-Host "Done! Bootstrapped $TargetObsidian" -ForegroundColor Green
}
finally {
    if (Test-Path -Path $TempDir) {
        Remove-Item -Path $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}


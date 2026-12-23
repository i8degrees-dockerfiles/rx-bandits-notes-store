#Requires -Version 5.1
param (
    [Parameter(Mandatory=$true)]
    [string]$VaultDir,

    [Parameter(Mandatory=$false)]
    [string]$OutputZip = ".\obsidian-template.zip",

    [Parameter(Mandatory=$false)]
    [string]$UploadUrl,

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

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$SourceObsidian = Join-Path -Path $VaultDir -ChildPath ".obsidian"
if (-not (Test-Path -Path $SourceObsidian -PathType Container)) {
    Write-Error "'$SourceObsidian' not found."
    exit 1
}

$TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("obsidian-pkg-" + [System.Guid]::NewGuid().ToString())
$StageDir = Join-Path -Path $TempDir -ChildPath ".obsidian"

try {
    New-Item -ItemType Directory -Path $StageDir -Force | Out-Null

    # Stage clean configuration
    & robocopy.exe $SourceObsidian $StageDir /E /XF "workspace.json" "workspace-mobile.json" "*.log" ".gitignore" /XD ".git" "cache" | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "Robocopy failed with exit code $LASTEXITCODE"
    }

    # Remove remotely-save credentials if present
    $RemotelySaveData = Join-Path -Path $StageDir -ChildPath "plugins\remotely-save\data.json"
    if (Test-Path -Path $RemotelySaveData) {
        Remove-Item -Path $RemotelySaveData -Force
    }

    # Resolve full path for ZipFile API
    $ResolvedOutputZip = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputZip)
    if (Test-Path -Path $ResolvedOutputZip) {
        Remove-Item -Path $ResolvedOutputZip -Force
    }

    # Build ZIP with UTF-8 entry encoding and POSIX forward slashes ('/') so Linux/Android unzip cleanly
    $ZipArchive = [System.IO.Compression.ZipFile]::Open($ResolvedOutputZip, [System.IO.Compression.ZipArchiveMode]::Create, [System.Text.Encoding]::UTF8)
    try {
        $BaseLen = $TempDir.TrimEnd('\', '/').Length + 1
        Get-ChildItem -Path $StageDir -Recurse -File | ForEach-Object {
            $RelativePath = $_.FullName.Substring($BaseLen).Replace('\', '/')
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $ZipArchive,
                $_.FullName,
                $RelativePath,
                [System.IO.Compression.CompressionLevel]::Optimal
            ) | Out-Null
        }
    }
    finally {
        $ZipArchive.Dispose()
    }

    Write-Host "Created clean template archive: $ResolvedOutputZip" -ForegroundColor Green

    # Optional: Upload directly to WebDAV via HTTP PUT
    if ($UploadUrl) {
        Write-Host "Uploading to $UploadUrl..."
        $Headers = @{}
        if ($Username) {
            $SecurePass = Read-Host -Prompt "Enter WebDAV password for $Username" -AsSecureString
            $BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecurePass)
            try {
                $PlainPass = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
                $Pair = "${Username}:${PlainPass}"
                $EncodedCreds = [System.Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($Pair))
                $Headers["Authorization"] = "Basic $EncodedCreds"
            }
            finally {
                [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)
            }
        }

        Invoke-WebRequest -Uri $UploadUrl -Method Put -InFile $ResolvedOutputZip -Headers $Headers -ContentType "application/zip" -UseBasicParsing
        Write-Host "Upload complete!" -ForegroundColor Green
    }
}
finally {
    if (Test-Path -Path $TempDir) {
        Remove-Item -Path $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}


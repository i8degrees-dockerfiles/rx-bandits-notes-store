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

$SourceObsidian = Join-Path -Path $VaultDir -ChildPath ".obsidian"
if (-not (Test-Path -Path $SourceObsidian -PathType Container)) {
    Write-Error "'$SourceObsidian' not found."
    exit 1
}

$TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("obsidian-pkg-" + [System.Guid]::NewGuid().ToString())
$StageDir = Join-Path -Path $TempDir -ChildPath ".obsidian"

try {
    New-Item -ItemType Directory -Path $StageDir -Force | Out-Null

    # Stage clean configuration, excluding local state, caches, and git metadata
    robocopy $SourceObsidian $StageDir /E /XF "workspace.json" "workspace-mobile.json" "*.log" ".gitignore" /XD ".git" "cache" | Out-Null

    # Remove remotely-save credentials if present
    $RemotelySaveData = Join-Path -Path $StageDir -ChildPath "plugins\remotely-save\data.json"
    if (Test-Path -Path $RemotelySaveData) {
        Remove-Item -Path $RemotelySaveData -Force
    }

    if (Test-Path -Path $OutputZip) {
        Remove-Item -Path $OutputZip -Force
    }

    Compress-Archive -Path $StageDir -DestinationPath $OutputZip -CompressionLevel Optimal
    Write-Host "Created clean template archive: $OutputZip" -ForegroundColor Green

    # Optional: Upload directly to WebDAV via HTTP PUT
    if ($UploadUrl) {
        Write-Host "Uploading to $UploadUrl..."
        if ($Username) {
            $SecurePass = Read-Host -Prompt "Enter WebDAV password for $Username" -AsSecureString
            $BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecurePass)
            $PlainPass = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
            $Pair = "${Username}:${PlainPass}"
            $EncodedCreds = [System.Convert]::ToBase64String([System.Text.Encoding]::ASCII.GetBytes($Pair))
            $Headers = @{ Authorization = "Basic $EncodedCreds" }
            Invoke-WebRequest -Uri $UploadUrl -Method Put -InFile $OutputZip -Headers $Headers -UseBasicParsing
        } else {
            Invoke-WebRequest -Uri $UploadUrl -Method Put -InFile $OutputZip -UseBasicParsing
        }
        Write-Host "Upload complete!" -ForegroundColor Green
    }
}
finally {
    if (Test-Path -Path $TempDir) {
        Remove-Item -Path $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}


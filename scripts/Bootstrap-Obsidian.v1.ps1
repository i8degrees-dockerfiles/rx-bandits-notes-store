param (
    [Parameter(Mandatory=$true)]
    [string]$ZipUrl,

    [Parameter(Mandatory=$true)]
    [string]$VaultDir,

    [Parameter(Mandatory=$false)]
    [string]$Username
)

$ErrorActionPreference = "Stop"

$TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("obsidian-bootstrap-" + [System.Guid]::NewGuid().ToString())
$ZipFile = Join-Path $TempDir "template.zip"
$ExtractDir = Join-Path $TempDir "extracted"

try {
    New-Item -ItemType Directory -Path $TempDir -Force | Out-Null

    Write-Host "Downloading template from $ZipUrl..."
    if ($Username) {
        $SecurePass = Read-Host -Prompt "Enter WebDAV password for $Username" -AsSecureString
        $BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecurePass)
        $PlainPass = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
        $Pair = "${Username}:${PlainPass}"
        $EncodedCreds = [System.Convert]::ToBase64String([System.Text.Encoding]::ASCII.GetBytes($Pair))
        $Headers = @{ Authorization = "Basic $EncodedCreds" }
        Invoke-WebRequest -Uri $ZipUrl -Headers $Headers -OutFile $ZipFile -UseBasicParsing
    } else {
        Invoke-WebRequest -Uri $ZipUrl -OutFile $ZipFile -UseBasicParsing
    }

    Expand-Archive -Path $ZipFile -DestinationPath $ExtractDir -Force

    # Handle zip archives that either wrap files in a .obsidian/ folder or place them at root
    $NestedObsidian = Join-Path $ExtractDir ".obsidian"
    if (Test-Path -Path $NestedObsidian -PathType Container) {
        $SourceDir = $NestedObsidian
    } else {
        $SourceDir = $ExtractDir
    }

    $TargetObsidian = Join-Path $VaultDir ".obsidian"
    New-Item -ItemType Directory -Path $TargetObsidian -Force | Out-Null

    robocopy $SourceDir $TargetObsidian /E /XF "workspace.json" "workspace-mobile.json" ".gitignore" /XD ".git" | Out-Null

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


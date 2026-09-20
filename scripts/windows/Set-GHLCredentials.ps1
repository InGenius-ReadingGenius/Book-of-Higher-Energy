<#
    Stores your GoHighLevel (GHL) Location ID and Private Integration Token
    in a locked-down secrets file in your home directory, outside of any
    project or repo.

    Run it from PowerShell:
        .\Set-GHLCredentials.ps1

    - The token is entered via a masked prompt and is never echoed or
      written to your shell history (interactive Read-Host prompts are not
      recorded by PSReadLine).
    - Re-running this script updates the existing entries in place instead
      of appending duplicates.
    - Only your Windows account can read the resulting file.
    - Only character counts are printed to confirm success — never the
      values themselves.
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$secretsDir  = Join-Path $env:USERPROFILE '.ghl'
$secretsFile = Join-Path $secretsDir 'credentials.env'

if (-not (Test-Path $secretsDir)) {
    New-Item -ItemType Directory -Path $secretsDir -Force | Out-Null
}

# --- Prompt for values ------------------------------------------------------

$locationId = Read-Host -Prompt 'GHL Location ID'
if ([string]::IsNullOrWhiteSpace($locationId)) {
    throw 'Location ID cannot be empty.'
}

$secureToken = Read-Host -Prompt 'GHL Private Integration Token' -AsSecureString
if ($secureToken.Length -eq 0) {
    throw 'Private Integration Token cannot be empty.'
}
$tokenLength = $secureToken.Length

$bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureToken)
try {
    $token = [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
} finally {
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}

# --- Merge into the existing file, replacing any prior entries -------------

$lines = @()
if (Test-Path $secretsFile) {
    $lines = @(Get-Content -Path $secretsFile -ErrorAction SilentlyContinue |
        Where-Object {
            $_ -notmatch '^GHL_LOCATION_ID=' -and
            $_ -notmatch '^GHL_PRIVATE_INTEGRATION_TOKEN='
        })
}

$lines += "GHL_LOCATION_ID=$locationId"
$lines += "GHL_PRIVATE_INTEGRATION_TOKEN=$token"

Set-Content -Path $secretsFile -Value $lines -Encoding UTF8

# Scrub the plaintext token from memory as soon as it's written.
$token = $null
[System.GC]::Collect()

# --- Lock the file down to the current user only ----------------------------

$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name

icacls $secretsFile /inheritance:r | Out-Null
icacls $secretsFile /grant:r "${currentUser}:(R,W)" | Out-Null

# --- Confirm without ever revealing the values ------------------------------

Write-Host "Saved to: $secretsFile"
Write-Host "GHL_LOCATION_ID stored ($($locationId.Length) characters)"
Write-Host "GHL_PRIVATE_INTEGRATION_TOKEN stored ($tokenLength characters)"

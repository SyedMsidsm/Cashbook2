# Makes Cash Book's permanent signing key. Run it once, yourself, in your own
# PowerShell window. You type the password; it is not printed.
#
# It writes two things:
#   <Folder>\cashbook.jks        the key itself (outside the project)
#   android\key.properties       the password, for building the app (Git ignores it)
#
# Lose the key or its password and no new version can be installed over the old
# one. Keep a copy of the .jks file and the password somewhere safe.
param(
    [string]$Folder = (Join-Path $HOME 'cashbook-key'),
    [string]$Properties = (Join-Path $PSScriptRoot 'android\key.properties')
)
$ErrorActionPreference = 'Stop'

$store = Join-Path $Folder 'cashbook.jks'
foreach ($file in $store, $Properties) {
    if (Test-Path $file) { throw "$file already exists. Nothing was changed." }
}
$keytool = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $keytool) { throw 'keytool (part of Java) was not found.' }

function Read-Password([string]$ask) {
    [System.Net.NetworkCredential]::new('', (Read-Host $ask -AsSecureString)).Password
}
$password = Read-Password 'New password for the key (8 or more characters)'
if ($password -cne (Read-Password 'Type it again')) { throw 'The two passwords are different. Nothing was changed.' }
# Spaces, backslashes and non-English letters can be read back differently.
if ($password.Length -lt 8 -or $password -notmatch '^[!-\[\]-~]+$') {
    throw 'Use 8 or more English letters, numbers or signs, with no spaces and no \. Nothing was changed.'
}

New-Item -ItemType Directory -Force $Folder | Out-Null
$env:CASHBOOK_KEY_PASSWORD = $password
try {
    & $keytool -genkeypair -keystore $store -storetype PKCS12 -alias cashbook `
        -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Abul Hasan Cash Book' `
        -storepass:env CASHBOOK_KEY_PASSWORD -keypass:env CASHBOOK_KEY_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'keytool could not make the key.' }
    Set-Content -Path $Properties -Encoding ascii -Value @(
        "storeFile=$($store -replace '\\', '/')"
        "storePassword=$password"
        'keyAlias=cashbook'
        "keyPassword=$password"
    )
    Write-Host "`nThe key's fingerprints (not secret; Google sign-in needs SHA1):"
    & $keytool -list -v -keystore $store -alias cashbook -storepass:env CASHBOOK_KEY_PASSWORD |
        Select-String 'SHA1:|SHA256:'
} finally {
    Remove-Item Env:CASHBOOK_KEY_PASSWORD
}
Write-Host "`nDone. Now copy $store to a safe place (for example your Google Drive) and write the password down."

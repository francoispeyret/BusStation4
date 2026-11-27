$ErrorActionPreference = 'Stop'
$inputDirectory = (Resolve-Path 'build/windows').Path
if (!(Test-Path -LiteralPath "$inputDirectory/BusStation4.exe" -PathType Leaf)) {
    throw 'BusStation4.exe est absent de l’export Windows.'
}
foreach ($key in 'ESIGNER_USERNAME', 'ESIGNER_PASSWORD', 'ESIGNER_CREDENTIAL_ID', 'ESIGNER_TOTP_SECRET') {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($key))) {
        throw "Secret GitHub manquant : $key."
    }
}

$download = 'https://www.ssl.com/download/codesigntool-for-linux-and-macos/'
$sha256 = 'ecdb16fb60c9be1145f450924b8b1e615bee08ac45180d5f66b47712a223a6ec'
$temp = (New-Item -ItemType Directory -Path (Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString()))).FullName
try {
    Invoke-WebRequest -Uri $download -OutFile "$temp/tool.zip"
    if ((Get-FileHash "$temp/tool.zip" -Algorithm SHA256).Hash -ne $sha256) {
        throw 'L’empreinte de CodeSignTool 1.3.3 ne correspond pas.'
    }
    Expand-Archive "$temp/tool.zip" "$temp/tool"
    $env:CODE_SIGN_TOOL_PATH = "$temp/tool"
    # Le lanceur Java lit les secrets en mémoire. Sa ligne de commande contient uniquement le chemin du binaire.
    '<Configuration status="OFF"><Loggers><Root level="off"/></Loggers></Configuration>' |
        Set-Content -LiteralPath "$temp/log4j2.xml" -Encoding utf8NoBOM
    $binaries = Get-ChildItem -LiteralPath $inputDirectory -Recurse -File -Force |
        Where-Object { $_.Extension -in '.exe', '.dll' }
    foreach ($binary in $binaries) {
        & java "-Dlog4j.configurationFile=$temp/log4j2.xml" --class-path "$temp/tool/jar/code_sign_tool-1.3.3.jar" "$PSScriptRoot/SignWindows.java" $binary.FullName *> $null
        if ($LASTEXITCODE -ne 0) {
            throw "CodeSignTool a échoué pour $($binary.Name) (code $LASTEXITCODE)."
        }
        $signature = Get-AuthenticodeSignature -LiteralPath $binary.FullName
        if ($signature.Status -ne 'Valid' -or $signature.SignatureType -ne 'Authenticode' -or !$signature.TimeStamperCertificate) {
            throw "Signature ou horodatage invalide pour $($binary.Name) ($($signature.Status))."
        }
    }
    [IO.Directory]::CreateDirectory("$env:GITHUB_WORKSPACE/build/release") | Out-Null
    [IO.Compression.ZipFile]::CreateFromDirectory($inputDirectory, "$env:GITHUB_WORKSPACE/build/release/BusStation4-windows-x86_64.zip")
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force
}

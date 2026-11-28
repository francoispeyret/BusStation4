param([string]$ReleaseArchive, [switch]$UnsignedRelease)

# Test natif en dossiers temporaires. Le Node officiel du runner a une signature horodatée.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = [IO.Path]::Combine([IO.Path]::GetTempPath(), 'BS4 update ' + [guid]::NewGuid().ToString('N'))
$install = [IO.Directory]::CreateDirectory("$root\Jeu portable").FullName
$saves = [IO.Directory]::CreateDirectory("$root\Godot\app_userdata\Bus Station 4").FullName
$target = "$install\Mon jeu.exe"
$helper = [IO.Path]::GetFullPath("$PSScriptRoot\..\updates\install.ps1")
$utf8 = [Text.UTF8Encoding]::new($false)
$oldNodeOptions = $env:NODE_OPTIONS

function New-Archive([string]$Executable, [string]$Name) {
    $sourceDir = [IO.Directory]::CreateDirectory("$root\source-$Name").FullName
    [IO.File]::Copy($Executable, "$sourceDir\BusStation4.exe")
    $path = "$root\$Name.zip"
    [IO.Compression.ZipFile]::CreateFromDirectory($sourceDir, $path)
    return $path
}

function Test-Install([string]$Name, [string]$Archive, [string]$Digest, [string]$ExpectedHash,
                      [string]$MessagePattern, [bool]$ShouldClose, [bool]$ShouldSucceed) {
    $work = [IO.Directory]::CreateDirectory("$saves\updates\$Name").FullName
    [IO.File]::Copy("$root\original.exe", $target, $true)
    $oldGame = Start-Process -FilePath $target -PassThru
    try {
        $arguments = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'RemoteSigned', '-File',
            ('"' + $helper + '"'), $oldGame.Id, ('"' + $Archive + '"'), ('"' + $target + '"'), $Digest, ('"' + $work + '"'))
        $installer = Start-Process powershell.exe -ArgumentList $arguments -PassThru
        $deadline = [datetime]::UtcNow.AddMinutes(2)
        while (!$installer.HasExited -and ![IO.File]::Exists("$work\ready") -and [datetime]::UtcNow -lt $deadline) {
            Start-Sleep -Milliseconds 100
        }
        if ([IO.File]::Exists("$work\ready") -ne $ShouldClose -or $oldGame.HasExited) {
            $status = if ([IO.File]::Exists("$work\result.txt")) { [IO.File]::ReadAllText("$work\result.txt") }
            throw "$Name : fermeture inattendue. $status"
        }
        if ($ShouldClose) { $oldGame.Kill(); $oldGame.WaitForExit() }
        if (!$installer.WaitForExit(15000) -or (($installer.ExitCode -eq 0) -ne $ShouldSucceed)) { throw "$Name : code de sortie inattendu." }
        if ([IO.File]::ReadAllText("$work\result.txt") -notmatch $MessagePattern) { throw "$Name : message incorrect." }
        if ((Get-FileHash -LiteralPath $target).Hash -ne $ExpectedHash) { throw "$Name : version installée incorrecte." }
        foreach ($file in $saveHashes.Keys) {
            if ((Get-FileHash -LiteralPath $file).Hash -ne $saveHashes[$file]) { throw "$Name : sauvegarde modifiée." }
        }
    } finally {
        # Les seuls processus visés sont ceux de cette installation temporaire.
        foreach ($proc in (Get-Process -Name 'Mon jeu' -ErrorAction SilentlyContinue)) {
            if ($proc.Path -eq $target) {
                try { $proc.Kill(); $proc.WaitForExit() } catch { if (!$proc.HasExited) { throw } }
            }
        }
        if ($installer -and !$installer.HasExited) { $installer.Kill(); $installer.WaitForExit() }
        $oldGame.Dispose()
        if ($installer) { $installer.Dispose() }
    }
}

try {
    $source = 'class Game { static void Main() { System.Threading.Thread.Sleep(System.Threading.Timeout.Infinite); } }'
    [IO.File]::WriteAllText("$root\fixture.cs", $source, $utf8)
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe "/out:$root\original.exe" "$root\fixture.cs"
    if ($LASTEXITCODE -ne 0) { throw 'Compilation du jeu témoin impossible.' }
    $original = (Get-FileHash -LiteralPath "$root\original.exe").Hash
    $saveHashes = @{}
    foreach ($entry in @{
        'cabinet.json' = '{"coach":"mistral","volume":42,"futurePreference":"keep"}'
        'score-historique.json' = '{"name":"BUS","score":1234,"distance":720}'
        'benchmark-historique.json' = '{"stages":[]}'
    }.GetEnumerator()) {
        $file = [IO.Path]::Combine($saves, $entry.Key)
        [IO.File]::WriteAllText($file, $entry.Value, $utf8)
        $saveHashes[$file] = (Get-FileHash -LiteralPath $file).Hash
    }
    $unsigned = New-Archive "$root\original.exe" 'unsigned'
    Test-Install 'empreinte' $unsigned ('0' * 64) $original 'intégrité' $false $false
    Test-Install 'signature' $unsigned (Get-FileHash -LiteralPath $unsigned).Hash $original 'signature' $false $false

    $node = (Get-Command node.exe).Source
    $signed = New-Archive $node 'signed'
    $digest = (Get-FileHash -LiteralPath $signed).Hash
    $env:NODE_OPTIONS = $null
    Test-Install 'installation' $signed $digest (Get-FileHash -LiteralPath $node).Hash 'installée' $true $true
    $env:NODE_OPTIONS = '--bs4-invalid-option-for-rollback-test'
    Test-Install 'restauration' $signed $digest $original 'restaurée' $true $false

    if ($ReleaseArchive) {
        $env:NODE_OPTIONS = $oldNodeOptions
        $package = (Resolve-Path -LiteralPath $ReleaseArchive).Path
        $packageHash = (Get-FileHash -LiteralPath $package).Hash
        if ($UnsignedRelease) {
            Test-Install 'release' $package $packageHash $original 'signature' $false $false
        } else {
            [IO.Compression.ZipFile]::ExtractToDirectory($package, "$root\reference")
            $reference = (Get-FileHash -LiteralPath "$root\reference\BusStation4.exe").Hash
            Test-Install 'release' $package $packageHash $reference 'installée' $true $true
        }
    }
    Write-Host 'Mise à jour Windows, restauration et conservation des sauvegardes vérifiées.'
} finally {
    $env:NODE_OPTIONS = $oldNodeOptions
    [IO.Directory]::Delete($root, $true)
}

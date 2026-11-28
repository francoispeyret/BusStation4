param([int]$GamePid, [string]$Archive, [string]$Target, [string]$Digest, [string]$Workspace)

$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false)
$result = [IO.Path]::Combine($Workspace, 'result.txt')

function Write-Result([string]$Message) {
    $pending = [IO.Path]::Combine($Workspace, 'result.pending')
    [IO.File]::WriteAllText($pending, $Message, $utf8)
    if ([IO.File]::Exists($result)) {
        [IO.File]::Replace($pending, $result, [System.Management.Automation.Language.NullString]::Value)
    } else {
        [IO.File]::Move($pending, $result)
    }
}

function Start-Game {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Target
    $info.WorkingDirectory = $installDir
    $info.UseShellExecute = $false
    return [Diagnostics.Process]::Start($info)
}

$parentExited = $false
$exitCode = 1
$problem = 'Impossible de préparer la mise à jour Windows.'
try {
    $Target = [IO.Path]::GetFullPath($Target)
    $installDir = [IO.Path]::GetDirectoryName($Target)
    $game = [Diagnostics.Process]::GetProcessById($GamePid)
    if ($game.MainModule.FileName -ne $Target) { throw 'process' }

    $problem = 'Le dossier du jeu doit être accessible en écriture pour installer la mise à jour.'
    $attributes = [IO.File]::GetAttributes($Target)
    if ($attributes -band ([IO.FileAttributes]::ReadOnly -bor [IO.FileAttributes]::ReparsePoint)) { throw 'target' }
    if ([IO.File]::Exists("$Target.update-lock")) {
        $problem = 'Une mise à jour de cette installation est déjà en cours.'
        throw 'busy'
    }
    $lock = [IO.FileStream]::new("$Target.update-lock", [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite,
        [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose)
    $prefix = [IO.Path]::Combine($installDir, '.busstation4-' + [guid]::NewGuid().ToString('N'))
    $staged = "$prefix.new.exe"
    $backup = "$prefix.previous.exe"
    $discard = "$prefix.failed.exe"

    $problem = "L’intégrité de l’archive de mise à jour Windows n’a pas pu être vérifiée."
    $inputFile = [IO.File]::Open($Archive, 'Open', 'Read', 'Read')
    if ($Digest -notmatch '\A[0-9a-fA-F]{64}\z' -or (Get-FileHash -InputStream $inputFile -Algorithm SHA256).Hash -ne $Digest) { throw 'digest' }
    $inputFile.Position = 0
    $problem = "L’archive ne contient pas l’exécutable Windows attendu."
    Add-Type -AssemblyName System.IO.Compression
    $zip = [IO.Compression.ZipArchive]::new($inputFile, [IO.Compression.ZipArchiveMode]::Read, $true)
    if ($zip.Entries.Count -ne 1 -or $zip.Entries[0].FullName -cne 'BusStation4.exe') { throw 'archive' }
    $problem = "Impossible de préparer l’exécutable dans le dossier du jeu (droits ou espace disque)."
    $output = [IO.File]::Open($staged, 'CreateNew', 'Write', 'None')
    $source = $zip.Entries[0].Open()
    $source.CopyTo($output)
    $output.Dispose()
    $source.Dispose()
    $zip.Dispose()
    $inputFile.Dispose()

    $problem = "La signature Windows ou l’horodatage de la mise à jour est invalide."
    $signature = Get-AuthenticodeSignature -LiteralPath $staged
    if ($signature.Status -ne 'Valid' -or $signature.SignatureType -ne 'Authenticode' -or !$signature.TimeStamperCertificate) { throw 'signature' }
    $installedSignature = Get-AuthenticodeSignature -LiteralPath $Target
    if ($installedSignature.SignerCertificate -and $installedSignature.SignerCertificate.Subject -cne $signature.SignerCertificate.Subject) {
        $problem = 'La nouvelle version a été signée par un autre éditeur.'
        throw 'publisher'
    }

    $problem = 'La fermeture du jeu a pris trop de temps pour installer la mise à jour.'
    if ($game.HasExited) { throw 'stopped' }
    [IO.File]::WriteAllBytes([IO.Path]::Combine($Workspace, 'ready'), [byte[]]@())
    if (!$game.WaitForExit(45000)) { throw 'timeout' }
    $parentExited = $true
    $problem = "Impossible de remplacer l’exécutable Windows, vérifie les droits et ferme les autres instances du jeu."
    for ($attempt = 0; ; $attempt++) {
        try {
            [IO.File]::Replace($staged, $Target, $backup)
            break
        } catch {
            # L’antivirus peut encore tenir le nouvel exécutable à la sortie du jeu.
            $win32Error = $_.Exception.GetBaseException().HResult -band 0xffff
            if ($win32Error -notin 32, 33 -or $attempt -ge 12 -or [IO.File]::Exists($backup)) { throw }
            Start-Sleep -Milliseconds 250
        }
    }
    $problem = 'Le démarrage de la nouvelle version a échoué.'
    Write-Result 'La mise à jour a été installée.'
    $newGame = Start-Game
    if ($newGame.WaitForExit(1500) -and $newGame.ExitCode -ne 0) { throw 'launch' }
    $exitCode = 0
    try { [IO.File]::Delete($backup) } catch {}
} catch {
    if ($parentExited -and [IO.File]::Exists($backup)) {
        try {
            if ([IO.File]::Exists($Target)) { [IO.File]::Replace($backup, $Target, $discard) }
            else { [IO.File]::Move($backup, $Target) }
            $problem = 'La mise à jour a échoué et la version précédente a été restaurée.'
        } catch {
            $problem = "La restauration a échoué. La version précédente se trouve dans « $backup »."
            $parentExited = $false
        }
    }
    try { Write-Result $problem } catch {}
    if ($parentExited) {
        try { (Start-Game).Dispose() } catch { Write-Result 'La mise à jour a échoué. Rouvre le jeu depuis son dossier.' }
    }
} finally {
    foreach ($resource in $output, $source, $zip, $inputFile, $newGame, $game) {
        if ($resource) { $resource.Dispose() }
    }
    foreach ($path in $staged, $discard) {
        if ($path) {
            try { [IO.File]::Delete($path) } catch {}
        }
    }
    if ($lock) { $lock.Dispose() }
}
exit $exitCode

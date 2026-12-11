[CmdletBinding()]
param(
    [string]$Repository = 'Hitman47/PC-Wake'
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$TemporaryRepository = Join-Path $env:TEMP ("PC-Wake-PublicClean-" + [guid]::NewGuid().ToString('N'))

function Invoke-NativeCommand {
    param(
        [Parameter(Mandatory = $true)][string]$Command,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [switch]$AllowFailure
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $hasNativePreference = Test-Path Variable:PSNativeCommandUseErrorActionPreference
    if ($hasNativePreference) { $previousNativePreference = $PSNativeCommandUseErrorActionPreference }

    try {
        $ErrorActionPreference = 'Continue'
        if ($hasNativePreference) { $PSNativeCommandUseErrorActionPreference = $false }
        $output = @(& $Command @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
        if ($hasNativePreference) { $PSNativeCommandUseErrorActionPreference = $previousNativePreference }
    }

    if (-not $AllowFailure -and $exitCode -ne 0) {
        $details = ($output | Out-String).Trim()
        throw "$Command a échoué (code $exitCode). $details"
    }

    return [pscustomobject]@{ ExitCode = $exitCode; Output = $output }
}

try {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw 'Git for Windows est requis.'
    }
    if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot '.git'))) {
        throw 'Ce dossier ne contient pas de dépôt Git. Exécute le script depuis le dépôt PC-Wake cloné.'
    }

    $repoRootResult = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'rev-parse', '--show-toplevel')
    $repoRoot = ($repoRootResult.Output | Out-String).Trim()
    if ([System.IO.Path]::GetFullPath($repoRoot) -ne [System.IO.Path]::GetFullPath($ProjectRoot)) {
        throw 'Le script doit être placé à la racine du dépôt Git.'
    }

    $branchResult = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'branch', '--show-current')
    $currentBranch = ($branchResult.Output | Out-String).Trim()
    if ($currentBranch -ne 'main') {
        throw "La branche active doit être main (branche actuelle : '$currentBranch'). Bascule sur main avant de relancer."
    }

    $remoteResult = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'remote', 'get-url', 'origin')
    $remoteUrl = ($remoteResult.Output | Out-String).Trim()
    $validRemote = $remoteUrl -match '^(https://github\.com/Hitman47/PC-Wake(?:\.git)?|git@github\.com:Hitman47/PC-Wake\.git)$'
    if ($Repository -ne 'Hitman47/PC-Wake' -or -not $validRemote) {
        throw "Le remote origin ne correspond pas au dépôt attendu ($Repository) : $remoteUrl"
    }

    $userNameResult = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'config', 'user.name') -AllowFailure
    $userEmailResult = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'config', 'user.email') -AllowFailure
    $userName = ($userNameResult.Output | Out-String).Trim()
    $userEmail = ($userEmailResult.Output | Out-String).Trim()
    if ($userNameResult.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($userName) -or
        $userEmailResult.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($userEmail)) {
        throw 'Configure git user.name et git user.email avant de créer le commit public.'
    }

    # Refuse to leave old history reachable through another branch or tag.
    $refsResult = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'ls-remote', '--heads', '--tags', 'origin')
    $extraRefs = @($refsResult.Output | ForEach-Object {
        $parts = ("$_" -split '\s+')
        if ($parts.Count -ge 2) { $parts[1] }
    } | Where-Object { $_ -and $_ -ne 'refs/heads/main' })
    if ($extraRefs.Count -gt 0) {
        throw "Le dépôt possède d'autres branches ou tags ($($extraRefs -join ', ')). Ils doivent aussi être nettoyés avant de rendre le dépôt public."
    }

    Write-Host 'Préparation d’une nouvelle histoire Git propre à partir des fichiers présents dans ce dossier.' -ForegroundColor Cyan
    Write-Host 'Les dossiers .git et .local, les fichiers de configuration SDK et le script WakeOnLAN.ps1 seront exclus.'
    Write-Host 'Le contenu de main ne sera remplacé qu’après affichage et validation de la liste des fichiers.' -ForegroundColor Yellow
    Write-Host ''

    New-Item -ItemType Directory -Path $TemporaryRepository -Force | Out-Null

    # Copy project files, but never copy the local/private config or the original PowerShell script.
    $robocopyArgs = @(
        $ProjectRoot,
        $TemporaryRepository,
        '/E', '/R:1', '/W:1', '/NFL', '/NDL', '/NJH', '/NJS', '/NC', '/NS',
        '/XD', '.git', '.local', '.gradle', '.idea', 'build', 'outputs',
        '/XF', 'local.properties', 'WakeOnLAN.ps1', '*.iml'
    )
    $copyOutput = @(& robocopy @robocopyArgs 2>&1)
    $copyExitCode = $LASTEXITCODE
    if ($copyExitCode -ge 8) {
        throw "La copie temporaire des sources a échoué (Robocopy $copyExitCode). $($copyOutput | Out-String)"
    }

    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'init', '--initial-branch=main') | Out-Null
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'config', 'user.name', $userName) | Out-Null
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'config', 'user.email', $userEmail) | Out-Null
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'remote', 'add', 'origin', $remoteUrl) | Out-Null
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'add', '--all') | Out-Null

    # Check that no local-only source/config slipped into the new index.
    $stagedFiles = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'diff', '--cached', '--name-only')
    $stagedNames = @($stagedFiles.Output | ForEach-Object { "$_" })
    $forbiddenFiles = @($stagedNames | Where-Object {
        $_ -match '(^|/)\.local/' -or $_ -match '(^|/)WakeOnLAN\.ps1$' -or $_ -match '(^|/)local\.properties$'
    })
    if ($forbiddenFiles.Count -gt 0) {
        throw "Des fichiers locaux ont été ajoutés par erreur : $($forbiddenFiles -join ', ')"
    }

    Write-Host ''
    Write-Host 'Fichiers qui seront publiés :' -ForegroundColor Cyan
    $stagedNames | Sort-Object | ForEach-Object { Write-Host "  $_" }
    Write-Host ''
    Write-Host 'Attention : le push suivant remplacera tout l’historique de la branche main par un seul commit.' -ForegroundColor Yellow
    $confirmation = Read-Host "Pour confirmer, tape exactement REWRITE $Repository"
    if ($confirmation -cne "REWRITE $Repository") {
        Write-Host 'Opération annulée. Aucun changement Git distant effectué.' -ForegroundColor Yellow
        exit 0
    }

    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'commit', '-m', 'Initial public PC Wake release') | Out-Null
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'fetch', 'origin', 'refs/heads/main') | Out-Null
    $expectedRemoteShaResult = Invoke-NativeCommand -Command 'git' -Arguments @('-C', $TemporaryRepository, 'rev-parse', 'FETCH_HEAD')
    $expectedRemoteSha = ($expectedRemoteShaResult.Output | Out-String).Trim()
    if ($expectedRemoteSha -notmatch '^[0-9a-f]{40,64}$') {
        throw 'Impossible de déterminer le commit distant à remplacer. Aucun push forcé effectué.'
    }

    Invoke-NativeCommand -Command 'git' -Arguments @(
        '-C', $TemporaryRepository,
        'push', "--force-with-lease=refs/heads/main:$expectedRemoteSha",
        'origin', 'HEAD:refs/heads/main'
    ) | Out-Null

    # Align the existing local clone to the newly published clean commit.
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'fetch', 'origin', 'main') | Out-Null
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'reset', '--hard', 'FETCH_HEAD') | Out-Null
    Invoke-NativeCommand -Command 'git' -Arguments @('-C', $ProjectRoot, 'branch', '--set-upstream-to=origin/main', 'main') -AllowFailure | Out-Null

    Write-Host ''
    Write-Host 'Historique public nettoyé et branche main publiée.' -ForegroundColor Green
    Write-Host "Dépôt : https://github.com/$Repository"
    Write-Host 'Les fichiers de configuration restent locaux dans .local et ne sont pas inclus dans le commit.'
    Write-Host 'Tu peux maintenant vérifier le dépôt, puis modifier sa visibilité en Public dans GitHub Settings si ce n’est pas déjà fait.'
}
finally {
    if (Test-Path -LiteralPath $TemporaryRepository) {
        Remove-Item -LiteralPath $TemporaryRepository -Recurse -Force -ErrorAction SilentlyContinue
    }
}

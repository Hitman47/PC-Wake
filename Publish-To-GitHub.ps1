[CmdletBinding()]
param(
    [string]$Repository = 'Hitman47/PC-Wake'
)

$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot

function Invoke-NativeCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Command,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    # PowerShell can turn native stderr output (including harmless Git warnings)
    # into PowerShell errors when ErrorActionPreference is Stop. Keep stderr
    # captured as output and use the native process exit code to detect failure.
    $previousErrorActionPreference = $ErrorActionPreference
    $hasNativePreference = Test-Path Variable:PSNativeCommandUseErrorActionPreference
    if ($hasNativePreference) {
        $previousNativePreference = $PSNativeCommandUseErrorActionPreference
    }

    try {
        $ErrorActionPreference = 'Continue'
        if ($hasNativePreference) {
            $PSNativeCommandUseErrorActionPreference = $false
        }

        $commandOutput = @(& $Command @Arguments 2>&1)
        $commandExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
        if ($hasNativePreference) {
            $PSNativeCommandUseErrorActionPreference = $previousNativePreference
        }
    }

    [pscustomobject]@{
        ExitCode = $commandExitCode
        Output   = $commandOutput
    }
}

try {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw 'Git est requis. Installe Git for Windows puis relance ce script.'
    }
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        throw 'GitHub CLI (gh) est requis. Installe GitHub CLI puis relance ce script.'
    }

    $auth = Invoke-NativeCommand -Command 'gh' -Arguments @('auth', 'status')
    if ($auth.Output.Count -gt 0) {
        $auth.Output | ForEach-Object { Write-Host $_ }
    }
    if ($auth.ExitCode -ne 0) {
        throw 'GitHub CLI n’est pas authentifié. Lance gh auth login puis relance ce script.'
    }

    if (-not (Test-Path '.git')) {
        $init = Invoke-NativeCommand -Command 'git' -Arguments @('init', '--initial-branch=main')
        if ($init.Output.Count -gt 0) {
            $init.Output | ForEach-Object { Write-Host $_ }
        }
        if ($init.ExitCode -ne 0) {
            throw 'Échec de git init.'
        }
    }

    # Listing remotes works even when no remote has been configured yet.
    $remotes = Invoke-NativeCommand -Command 'git' -Arguments @('remote')
    if ($remotes.Output.Count -gt 0) {
        $remotes.Output | ForEach-Object { Write-Host $_ }
    }
    if ($remotes.ExitCode -ne 0) {
        throw 'Impossible de lire la liste des remotes Git.'
    }

    $remoteNames = @($remotes.Output | ForEach-Object { "$($_)".Trim() } | Where-Object { $_ })
    if ($remoteNames -contains 'origin') {
        $remoteUrlResult = Invoke-NativeCommand -Command 'git' -Arguments @('remote', 'get-url', 'origin')
        $remoteUrl = ($remoteUrlResult.Output | Out-String).Trim()
        if ($remoteUrlResult.ExitCode -ne 0) {
            throw 'Le remote origin existe, mais son URL ne peut pas être lue. Le script s’arrête sans modifier le dépôt.'
        }
        throw "Un remote origin existe déjà ($remoteUrl). Le script s'arrête pour ne pas modifier un dépôt existant."
    }

    $add = Invoke-NativeCommand -Command 'git' -Arguments @('add', '--all')
    if ($add.Output.Count -gt 0) {
        $add.Output | ForEach-Object { Write-Host $_ }
    }
    if ($add.ExitCode -ne 0) {
        throw 'Échec de git add.'
    }

    # Check whether this repository already has an initial commit.
    $head = Invoke-NativeCommand -Command 'git' -Arguments @('rev-parse', '--quiet', '--verify', 'HEAD')
    if ($head.ExitCode -ne 0) {
        $commit = Invoke-NativeCommand -Command 'git' -Arguments @('commit', '-m', 'Initial PC Wake Android app')
        if ($commit.Output.Count -gt 0) {
            $commit.Output | ForEach-Object { Write-Host $_ }
        }
        if ($commit.ExitCode -ne 0) {
            throw 'Échec du commit initial. Vérifie la configuration git user.name et user.email.'
        }
    }

    $publish = Invoke-NativeCommand -Command 'gh' -Arguments @(
        'repo', 'create', $Repository, '--public', '--source', '.', '--remote', 'origin', '--push'
    )
    if ($publish.Output.Count -gt 0) {
        $publish.Output | ForEach-Object { Write-Host $_ }
    }
    if ($publish.ExitCode -ne 0) {
        throw 'La création ou la publication GitHub a échoué. Vérifie le nom du dépôt et les droits du compte.'
    }

    Write-Host "Dépôt public publié : https://github.com/$Repository"
}
finally {
    Pop-Location
}

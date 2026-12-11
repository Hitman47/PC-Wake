[CmdletBinding()]
param(
    [string]$SourceScriptPath,
    [string]$OutputPath
)

$ErrorActionPreference = 'Stop'

# Resolve the script directory at runtime. Automatic variables such as
# $PSScriptRoot are not reliable in parameter default expressions on all
# Windows PowerShell invocation paths.
$scriptDirectory = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDirectory)) {
    $scriptFilePath = $MyInvocation.MyCommand.Path
    if (-not [string]::IsNullOrWhiteSpace($scriptFilePath)) {
        $scriptDirectory = Split-Path -Parent $scriptFilePath
    }
}
if ([string]::IsNullOrWhiteSpace($scriptDirectory)) {
    $scriptDirectory = (Get-Location).Path
}

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $OutputPath = Join-Path $scriptDirectory '.local\pc-wake-config.json'
}

function Select-SourceScript {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = [System.Windows.Forms.OpenFileDialog]::new()
    $dialog.Title = 'Sélectionner le script WakeOnLAN.ps1 existant'
    $dialog.Filter = 'Scripts PowerShell (*.ps1)|*.ps1|Tous les fichiers (*.*)|*.*'
    $dialog.CheckFileExists = $true
    if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
        throw 'Aucun script PowerShell sélectionné.'
    }
    return $dialog.FileName
}

function Get-QuotedAssignment {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$VariableName
    )

    $pattern = '(?im)^\s*\$' + [regex]::Escape($VariableName) + '\s*=\s*["''](?<value>[^"'']+)["'']'
    $match = [regex]::Match($Text, $pattern)
    if (-not $match.Success) {
        throw "Impossible de trouver une affectation texte pour `$${VariableName} dans le script source."
    }
    return $match.Groups['value'].Value.Trim()
}

function Get-NumericAssignment {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$VariableName
    )

    $pattern = '(?im)^\s*\$' + [regex]::Escape($VariableName) + '\s*=\s*(?<value>\d+)\b'
    $match = [regex]::Match($Text, $pattern)
    if (-not $match.Success) {
        throw "Impossible de trouver une affectation numérique pour `$${VariableName} dans le script source."
    }
    return [int]$match.Groups['value'].Value
}

try {
    if ([string]::IsNullOrWhiteSpace($SourceScriptPath)) {
        $candidate = Join-Path $scriptDirectory 'WakeOnLAN.ps1'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            $SourceScriptPath = $candidate
        }
        else {
            $SourceScriptPath = Select-SourceScript
        }
    }

    $resolvedSource = (Resolve-Path -LiteralPath $SourceScriptPath).Path
    $sourceText = [System.IO.File]::ReadAllText($resolvedSource)

    $macAddress = Get-QuotedAssignment -Text $sourceText -VariableName 'TargetMacAddress'
    $broadcastAddress = Get-QuotedAssignment -Text $sourceText -VariableName 'BroadcastIPv4'
    $udpPort = Get-NumericAssignment -Text $sourceText -VariableName 'UdpPort'

    if ($macAddress -notmatch '(?i)^(([0-9a-f]{2}[:-]){5}[0-9a-f]{2}|[0-9a-f]{12})$') {
        throw "Adresse MAC invalide extraite du script : $macAddress"
    }
    if ($udpPort -lt 1 -or $udpPort -gt 65535) {
        throw "Port UDP hors limites : $udpPort"
    }

    $ipv4Octet = '(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])'
    $ipv4Pattern = '^' + $ipv4Octet + '(\.' + $ipv4Octet + '){3}$'
    if ($broadcastAddress -notmatch $ipv4Pattern) {
        throw "Adresse de broadcast IPv4 invalide : $broadcastAddress"
    }

    $config = [ordered]@{
        schemaVersion = 1
        macAddress = $macAddress
        broadcastAddress = $broadcastAddress
        udpPort = $udpPort
    }
    $json = $config | ConvertTo-Json -Depth 3

    if ([System.IO.Path]::IsPathRooted($OutputPath)) {
        $resolvedOutput = [System.IO.Path]::GetFullPath($OutputPath)
    }
    else {
        $resolvedOutput = [System.IO.Path]::GetFullPath((Join-Path $scriptDirectory $OutputPath))
    }
    $outputDirectory = Split-Path -Parent $resolvedOutput
    if (-not (Test-Path -LiteralPath $outputDirectory)) {
        New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
    }

    [System.IO.File]::WriteAllText(
        $resolvedOutput,
        $json + [Environment]::NewLine,
        [System.Text.UTF8Encoding]::new($false)
    )

    Write-Host ''
    Write-Host 'Configuration locale exportée.' -ForegroundColor Green
    Write-Host "Source : $resolvedSource"
    Write-Host "Fichier privé : $resolvedOutput"
    Write-Host ''
    Write-Host 'Transfère ce JSON sur ta tablette, puis PC Wake > Configuration > Importer un fichier JSON.' -ForegroundColor Cyan
    Write-Host 'L’adresse IP source du portable n’a volontairement pas été copiée.'
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}

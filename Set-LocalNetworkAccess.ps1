<#
.SYNOPSIS
    Allows Chrome and Edge to reach local network devices (QuickDeposit scanner)
    from Chase / J.P. Morgan domains.

.DESCRIPTION
    Implements the "QuickDeposit Scanner connection instructions" for the
    Chrome 154 / Edge 155 update. Under each browser's policy key it creates the
    LocalNetworkAccessAllowedForUrls list with these string (REG_SZ) entries:
        [*].jpmorgan.com
        [*].chase.com

    List policies use numbered value names ("1", "2", ...). Existing entries are
    preserved, and entries already present are not duplicated, so the script is
    safe to run more than once.

    Must be run from an elevated (Administrator) PowerShell. Windows only.
    If the browser is managed by Group Policy / MDM, deploy the setting there
    instead - a domain GPO will overwrite local registry values.

.PARAMETER Remove
    Removes the two entries added by this script (leaves any others alone).

.PARAMETER RestartBrowsers
    Closes running Chrome / Edge processes so the policy takes effect.
    Unsaved work in those browsers may be lost, so this is opt-in.

.EXAMPLE
    .\Set-LocalNetworkAccess.ps1

.EXAMPLE
    .\Set-LocalNetworkAccess.ps1 -RestartBrowsers

.EXAMPLE
    .\Set-LocalNetworkAccess.ps1 -Remove
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Remove,
    [switch]$RestartBrowsers
)

$ErrorActionPreference = 'Stop'

# --- Elevation check -------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal(
    [Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'This script must be run as Administrator (HKEY_LOCAL_MACHINE is modified).'
}

# --- Settings --------------------------------------------------------------
$urls = @('[*].jpmorgan.com', '[*].chase.com')

$browsers = @(
    @{ Name = 'Chrome'; Process = 'chrome'
       Key  = 'HKLM:\SOFTWARE\Policies\Google\Chrome\LocalNetworkAccessAllowedForUrls' },
    @{ Name = 'Edge';   Process = 'msedge'
       Key  = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge\LocalNetworkAccessAllowedForUrls' }
)

# --- Apply -----------------------------------------------------------------
foreach ($b in $browsers) {
    $key = $b.Key
    Write-Host "[$($b.Name)] $key"

    if ($Remove) {
        if (-not (Test-Path $key)) { Write-Host '  Nothing to remove.'; continue }
        $props = Get-ItemProperty -Path $key
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -notmatch '^PS' -and $urls -contains $p.Value) {
                if ($PSCmdlet.ShouldProcess("$key\$($p.Name)", "Remove '$($p.Value)'")) {
                    Remove-ItemProperty -Path $key -Name $p.Name
                    Write-Host "  Removed '$($p.Value)'"
                }
            }
        }
        continue
    }

    if (-not (Test-Path $key)) {
        if ($PSCmdlet.ShouldProcess($key, 'Create policy key')) {
            New-Item -Path $key -Force | Out-Null
        }
    }

    # Collect existing entries and the highest numbered value name in use.
    $existing = @()
    $maxIndex = 0
    if (Test-Path $key) {
        $props = Get-ItemProperty -Path $key
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -match '^PS') { continue }
            $existing += [string]$p.Value
            $n = 0
            if ([int]::TryParse($p.Name, [ref]$n) -and $n -gt $maxIndex) { $maxIndex = $n }
        }
    }

    foreach ($url in $urls) {
        if ($existing -contains $url) {
            Write-Host "  Already present: $url"
            continue
        }
        $maxIndex++
        if ($PSCmdlet.ShouldProcess("$key\$maxIndex", "Set REG_SZ '$url'")) {
            New-ItemProperty -Path $key -Name ([string]$maxIndex) `
                -Value $url -PropertyType String -Force | Out-Null
            Write-Host "  Added '$url' as value '$maxIndex'"
        }
    }
}

# --- Restart browsers (optional) -------------------------------------------
if ($RestartBrowsers) {
    foreach ($b in $browsers) {
        $procs = Get-Process -Name $b.Process -ErrorAction SilentlyContinue
        if ($procs -and $PSCmdlet.ShouldProcess($b.Name, 'Close running browser')) {
            $procs | Stop-Process -Force
            Write-Host "Closed $($b.Name). Reopen it to load the policy."
        }
    }
}
else {
    Write-Host ''
    Write-Host 'Done. Close and restart Chrome / Edge for the change to take effect.'
    Write-Host 'Verify at chrome://policy or edge://policy (click "Reload policies").'
}

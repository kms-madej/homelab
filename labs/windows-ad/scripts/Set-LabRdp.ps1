<#
.SYNOPSIS
Włącza lub wyłącza RDP (z NLA) na maszynie labu.

.DESCRIPTION
RDP włączaj tylko na czas pracy (np. do zebrania materiałów do dokumentacji) i wyłącz po zakończeniu.
Pamiętaj też o usunięciu tymczasowej reguły zapory na routerze (sekcja 13 runbooka).

.PARAMETER Disable
Wyłącza RDP i regułę zapory Windows.

.EXAMPLE
.\Set-LabRdp.ps1
.\Set-LabRdp.ps1 -Disable
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Disable
)

$ErrorActionPreference = "Stop"
$key = "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server"
$nla = "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp"

if ($Disable) {
    if ($PSCmdlet.ShouldProcess("RDP", "Wyłączenie")) {
        Set-ItemProperty -Path $key -Name fDenyTSConnections -Value 1
        Disable-NetFirewallRule -DisplayGroup "Remote Desktop"
    }
}
else {
    if ($PSCmdlet.ShouldProcess("RDP", "Włączenie z NLA")) {
        Set-ItemProperty -Path $key -Name fDenyTSConnections -Value 0
        Set-ItemProperty -Path $nla -Name UserAuthentication -Value 1
        Enable-NetFirewallRule -DisplayGroup "Remote Desktop"
    }
}

$state = if ((Get-ItemProperty $key).fDenyTSConnections -eq 0) { "włączony" } else { "wyłączony" }
Write-Host "RDP: $state"

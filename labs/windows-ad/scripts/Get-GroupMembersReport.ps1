<#
.SYNOPSIS
Raport członków grup labu (rekurencyjnie), tylko odczyt.

.PARAMETER GroupFilter
Wzorzec nazwy grup, domyślnie GG_* i DL_*.

.EXAMPLE
.\Get-GroupMembersReport.ps1 | Format-Table -AutoSize
#>
[CmdletBinding()]
param(
    [string[]]$GroupFilter = @("GG_*", "DL_*")
)

Import-Module ActiveDirectory

foreach ($pattern in $GroupFilter) {
    foreach ($g in Get-ADGroup -Filter "Name -like '$pattern'" | Sort-Object Name) {
        $members = Get-ADGroupMember -Identity $g -Recursive -ErrorAction SilentlyContinue
        if (-not $members) {
            [pscustomobject]@{ Group = $g.Name; Scope = $g.GroupScope; Member = "(brak)"; Type = "" }
            continue
        }
        foreach ($m in $members) {
            [pscustomobject]@{ Group = $g.Name; Scope = $g.GroupScope; Member = $m.SamAccountName; Type = $m.objectClass }
        }
    }
}

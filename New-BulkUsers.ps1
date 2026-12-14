<#
  New-BulkUsers.ps1
  Bulk onboarding for Northgate Community Services (INC-1005)
  Creates disabled AD users from an HR CSV, safely handling duplicate
  names, special characters, and reruns. Supports -WhatIf for a dry run.

  Usage:
    .\New-BulkUsers.ps1 -CsvPath C:\IT\Onboarding\fieldservices-hires.csv -WhatIf
    .\New-BulkUsers.ps1 -CsvPath C:\IT\Onboarding\fieldservices-hires.csv

  CSV columns: FirstName, LastName, EmployeeID, Title, Phone
#>
[CmdletBinding(SupportsShouldProcess)]
param(
  [Parameter(Mandatory)][string]$CsvPath,
  [string]$Department = "Field Services",
  [string]$Group      = "GG-FieldServices",
  [string]$Ticket     = "INC-1005"
)

Import-Module ActiveDirectory
Add-Type -AssemblyName System.Web

$domain  = Get-ADDomain
$ou      = "OU=$Department,OU=Users,OU=Northgate,$($domain.DistinguishedName)"
$stamp   = Get-Date -Format "yyyyMMdd-HHmm"
$logPath = Join-Path (Split-Path $CsvPath) "bulk-results-$stamp.csv"
$usedSam = New-Object 'System.Collections.Generic.HashSet[string]'
$usedCn  = New-Object 'System.Collections.Generic.HashSet[string]'
$results = @()

foreach ($row in Import-Csv $CsvPath) {
  $first = $row.FirstName.Trim()
  $last  = $row.LastName.Trim()
  $empId = $row.EmployeeID.Trim()

  # 1. Skip anyone who already has an account, so the script is safe to rerun
  if (Get-ADUser -LDAPFilter "(employeeID=$empId)") {
    $results += [pscustomobject]@{EmployeeID=$empId; Name="$first $last"; Username="(existing)"; Status="Skipped: already exists"}
    continue
  }

  # 2. Clean username: lowercase letters and dot only (O'Brien becomes obrien)
  $base = ("$first.$last".ToLower() -replace "[^a-z.]", "")
  if ($base.Length -gt 18) { $base = $base.Substring(0,18) }
  $sam = $base; $n = 2
  while ($usedSam.Contains($sam) -or (Get-ADUser -LDAPFilter "(sAMAccountName=$sam)")) { $sam = "$base$n"; $n++ }

  # 3. Unique object name: two Daniel Kims cannot share a name in one OU
  $cn = "$first $last"
  if ($usedCn.Contains($cn) -or (Get-ADUser -LDAPFilter "(cn=$cn)" -SearchBase $ou)) { $cn = "$first $last ($empId)" }

  # 4. Random password nobody sees; account stays disabled until day one
  $pw = [System.Web.Security.Membership]::GeneratePassword(20,4)
  $params = @{
    Name                  = $cn
    GivenName             = $first
    Surname               = $last
    DisplayName           = "$first $last"
    SamAccountName        = $sam
    UserPrincipalName     = "$sam@$($domain.DNSRoot)"
    EmployeeID            = $empId
    Title                 = $row.Title
    Department            = $Department
    Company               = "Northgate Community Services"
    OfficePhone           = $row.Phone
    Path                  = $ou
    AccountPassword       = (ConvertTo-SecureString $pw -AsPlainText -Force)
    ChangePasswordAtLogon = $true
    Enabled               = $false
    Description           = "Created via $Ticket on $stamp. Enable on start date after ID check."
  }

  if ($PSCmdlet.ShouldProcess("$cn [$sam]", "Create disabled AD user in $Department")) {
    try {
      New-ADUser @params -ErrorAction Stop
      Add-ADGroupMember -Identity $Group -Members $sam -ErrorAction Stop
      $status = "Created (disabled until start date)"
    } catch {
      $status = "ERROR: $($_.Exception.Message)"
    }
  } else {
    $status = "Dry run: would create"
  }

  [void]$usedSam.Add($sam); [void]$usedCn.Add($cn)
  $results += [pscustomobject]@{EmployeeID=$empId; Name=$cn; Username=$sam; Status=$status}
}

$results | Export-Csv $logPath -NoTypeInformation -WhatIf:$false
$results | Format-Table -AutoSize
Write-Host "Results log saved to $logPath" -ForegroundColor Green

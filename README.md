# Northgate Community Services: Active Directory Lab

A scenario based IT Specialist lab built on Microsoft Azure. I stood up a Windows Server 2025 domain controller for a fictional 60 person organization, designed its directory structure and access model, then worked a queue of real service desk tickets covering the full user lifecycle: onboarding, account lockout, department transfer, termination, and bulk onboarding with PowerShell automation.

Every ticket is documented the way a working service desk documents it: issue, verification, findings, action, follow up, and confirmation.

## The Scenario

Northgate Community Services is a fictional nonprofit with about 60 staff across Finance, HR (Human Resources), Operations, and Field Services. As the IT Specialist, my job was to build the company's first managed Windows domain, `corp.northgate.lab`, and then support its users through the tickets in the queue.

## Architecture

| Component | Detail |
|---|---|
| Cloud platform | Microsoft Azure, East US |
| Server | DC01, Windows Server 2025 Datacenter, Standard_D2nls_v6 (2 vCPU (virtual CPU), 4 GiB RAM) |
| Roles | AD DS (Active Directory Domain Services), DNS (Domain Name System), Global Catalog |
| Domain | corp.northgate.lab (NetBIOS (Network Basic Input/Output System) name NORTHGATE), Windows Server 2025 functional level |
| Network | Azure virtual network, DC01 on a static private IP of 172.16.0.4 |
| DNS design | Virtual network DNS points to DC01; DC01 forwards external queries to Azure's resolver (168.63.129.16) |
| Storage | Operating system on Standard SSD (Solid State Drive); AD database, logs, and SYSVOL on a dedicated data disk with host caching set to None, per Microsoft guidance for domain controllers in Azure |

## Directory Design

```
corp.northgate.lab
└── Northgate
    ├── Users
    │   ├── Finance
    │   ├── HR
    │   ├── Operations
    │   └── Field Services
    ├── Groups
    ├── Computers
    ├── Service Accounts
    └── Disabled Users
```

**Access model: AGDLP** (Accounts into Global groups, Global groups into Domain Local groups, Domain Local groups receive Permissions).

| Global group (people) | Nested in Domain Local group | Permission |
|---|---|---|
| GG-Finance | DL-Share-Finance-RW | Modify on \\\\DC01\\Finance |
| GG-HR | DL-Share-HR-RW | Modify on \\\\DC01\\HR |
| GG-Operations | (reserved for future resources) | |
| GG-FieldServices | (reserved for future resources) | |

Share folders have inheritance removed, so only Domain Admins, SYSTEM, and the matching Domain Local group have access. Ordinary domain users are denied by default.

## Security Controls

| Control | Why it matters |
|---|---|
| RDP (Remote Desktop Protocol) restricted to a single source IP through the NSG (Network Security Group) | Exposed RDP is brute forced within minutes of a VM going live |
| Auto shutdown at 11 PM and a monthly budget with alerts | Cost control and a smaller attack window |
| Account lockout after 5 failed attempts for 15 minutes | Slows password guessing attacks |
| AD Recycle Bin enabled | Deleted objects can be restored with all attributes |
| Terminated accounts disabled, not deleted, with a 90 day retention stamp | Preserves the SID (Security Identifier) for audit logs and file ownership |
| Bulk accounts created disabled with random passwords nobody knows | No usable idle accounts before the start date |
| Identity verification and callback before any password reset | Defends against help desk social engineering |

## Ticket Log

| Ticket | Type | Summary | Skill demonstrated |
|---|---|---|---|
| [INC-1000](tickets/INC-1000.md) | Infrastructure | Azure deployment blocked by region policy and quota limits | Cloud troubleshooting with the Azure CLI (Command Line Interface) |
| [INC-1001](tickets/INC-1001.md) | Onboarding | New hire Maria Lopez, Finance | Account creation, attributes, group based access |
| [INC-1002](tickets/INC-1002.md) | Access | James Carter locked out | Identity verification, lockout investigation (Event 4740), unlock and reset |
| [INC-1003](tickets/INC-1003.md) | Change | Dana Reed transfers Finance to HR | Least privilege, removing old access, before and after evidence |
| [INC-1004](tickets/INC-1004.md) | Offboarding | Involuntary termination of Kevin Moss | Timed disablement, access removal, audit trail, retention |
| [INC-1005](tickets/INC-1005.md) | Automation | 15 Field Services hires from an HR spreadsheet | PowerShell bulk provisioning, data validation, dry runs, idempotency |

## Automation

[`scripts/New-BulkUsers.ps1`](scripts/New-BulkUsers.ps1) creates users in bulk from an HR CSV file. It:

* Skips anyone whose employee ID already exists, so it is safe to run more than once
* Builds clean usernames and strips characters such as apostrophes (O'Brien becomes obrien)
* Resolves duplicate names (a second Daniel Kim becomes daniel.kim2)
* Creates accounts disabled with random passwords, ready for day one enablement after an ID check
* Supports `-WhatIf` for a dry run before any change is made
* Writes a timestamped results log for the ticket record

## Skills Demonstrated

* Windows Server 2025, Active Directory Domain Services, DNS
* Active Directory Users and Computers, PowerShell ActiveDirectory module
* Microsoft Azure: virtual machines, virtual networks, NSGs, quotas, policy, Cloud Shell, cost management
* Identity and access management: AGDLP, least privilege, joiner, mover, leaver processes
* Service desk practice: verification, investigation, documentation, audit evidence

## Lessons Learned

1. **Check the platform's limits before building.** The first deployment attempts failed because of a hidden region policy and zero vCPU quotas on a student subscription. Querying policy and SKU (Stock Keeping Unit) availability with the Azure CLI found the cause in minutes after hours of trial and error in the portal.
2. **Read the data before automating it.** The HR spreadsheet contained a duplicate name and an apostrophe, either of which would have broken a naive script.
3. **Removing access matters as much as granting it.** Transfers and terminations are where privilege creep and audit findings come from.
4. **The resolution note is part of the work.** If it is not documented, it did not happen as far as an auditor is concerned.

## What Comes Next

This lab is the foundation for the rest of the series: Group Policy, Microsoft 365 and Entra ID, hybrid identity with Entra Connect, monitoring, patch and vulnerability management, backup and recovery, and Infrastructure as Code.

## Screenshots

Build evidence is below. Ticket evidence is embedded in each ticket file.

![BUILD-01-available-vm-sizes](screenshots/BUILD-01-available-vm-sizes.png)

![BUILD-02-os-disk-configuration](screenshots/BUILD-02-os-disk-configuration.png)

![BUILD-03-deployment-complete](screenshots/BUILD-03-deployment-complete.png)

![BUILD-04-server-manager-dc01](screenshots/BUILD-04-server-manager-dc01.png)

![BUILD-05-ntds-data-disk](screenshots/BUILD-05-ntds-data-disk.png)

![BUILD-06-adds-role-installed](screenshots/BUILD-06-adds-role-installed.png)

![BUILD-07-domain-verified](screenshots/BUILD-07-domain-verified.png)

![BUILD-08-dns-verified](screenshots/BUILD-08-dns-verified.png)

![BUILD-09-ous-groups-shares](screenshots/BUILD-09-ous-groups-shares.png)

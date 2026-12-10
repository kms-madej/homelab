# Lab: Windows Server i Active Directory

Środowisko domenowe zbudowane na Proxmoxie jako część mojego homelabu: kontroler domeny (Windows Server 2025) z DNS i DHCP, klient Windows 11, struktura AD, udział plikowy z uprawnieniami, polityki grup i drukarka. Lab służy do nauki administracji oraz jako środowisko do ćwiczeń awaryjnych (break & fix).

Adresy w repo to zakres dokumentacyjny `192.0.2.0/24` (RFC 5737), domena `ad.lab.test`. Prawdziwe adresy i dane nie trafiają do repo.

## Architektura

```mermaid
flowchart LR
  inet((Internet)) --- home[Router domowy]
  home --- owrt[OpenWRT w VM<br/>strefy: wan, lan, test]
  subgraph px[Proxmox]
    owrt --- br[Bridge z obsługą VLAN]
    br --- dc[DC01<br/>192.0.2.2<br/>AD DS, DNS, DHCP, pliki]
    br --- cl[WIN11-01<br/>192.0.2.150<br/>klient domenowy]
  end
```

Więcej: [`docs/lab-architecture.md`](docs/lab-architecture.md), pozostałe diagramy w [`docs/diagrams/`](docs/diagrams/).

## Co lab pokazuje

| Obszar | Dokument | Skrypt |
|-|-|-|
| AD DS i DNS | [`docs/ad-dns.md`](docs/ad-dns.md) | `Install-LabForest.ps1`, `Set-LabDns.ps1` |
| DHCP | [`docs/dhcp.md`](docs/dhcp.md) | `Install-LabDhcp.ps1` |
| OU, grupy, delegacja (AGDLP) | [`docs/ou-and-groups.md`](docs/ou-and-groups.md) | `New-LabAdStructure.ps1`, `New-LabUsers.ps1` |
| Udział SMB i NTFS | [`docs/file-share-permissions.md`](docs/file-share-permissions.md) | `New-DeptFolders.ps1` |
| Polityki grup | [`docs/gpo.md`](docs/gpo.md) | `New-LabPasswordPolicy.ps1` |
| Drukarki | [`docs/printing.md`](docs/printing.md) | |
| Ćwiczenia awaryjne | [`docs/break-and-fix-log.md`](docs/break-and-fix-log.md) | `Test-LabHealth.ps1` |

## Jak odtworzyć

- Krok po kroku (GUI i PowerShell): [`runbooks/build-lab.md`](runbooks/build-lab.md).
- Skryptami: [`runbooks/rebuild-lab.md`](runbooks/rebuild-lab.md).
- Awarie: [`runbooks/`](runbooks/) (klient bez DC, DHCP po restarcie DC, GPO nie działa).

## Struktura katalogu

```
labs/windows-ad/
├── README.md
├── docs/            # opis architektury i decyzji, diagramy, fiszki Anki
├── runbooks/        # budowa, odtworzenie, awarie
└── scripts/         # skrypty PowerShell (README w środku)
```

## Stan i ograniczenia

- Jeden kontroler domeny, role DC, DHCP, pliki i wydruk na jednej VM (kompromis labu; w produkcji role rozdziela się).
- Skrypty nie były jeszcze uruchamiane w labie od początku do końca. Wyniki testów dopisuję do [`scripts/README.md`](scripts/README.md).
- W planie: drugi DC, kopia stanu systemu, Recycle Bin, LAPS.

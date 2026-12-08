# WindowsServer + Windows11

Lab Active Directory w Proxmoxie: kontroler domeny (Windows Server 2025) i klient Windows 11.

Adresacja w dokumentacji pochodzi z zakresu przykładowego `192.0.2.0/24` (RFC 5737). W labie używam innych adresów, układ jest taki sam:

| Rola | Adres |
|-|-|
| Podsieć labu | `192.0.2.0/24` |
| Router OpenWRT (brama) | `192.0.2.1` |
| DC01 | `192.0.2.2` |
| Zakres DHCP | `192.0.2.100` - `192.0.2.200` |

Pozostałe wartości specyficzne dla mojej sieci zapisuję jako placeholdery:

| Placeholder | Znaczenie |
|-|-|
| `<MAC_ADDRESS>` | adres MAC karty VM |
| `<VM_UUID>` | UUID z ustawień SMBIOS |
| `<BRIDGE>` | bridge w Proxmoxie |
| `<VLAN_TAG>` | tag VLAN labu |
| `<STORAGE>` | storage w Proxmoxie |
| `<ADMIN_PASSWORD>` | hasło lokalnego Administratora |
| `<DSRM_PASSWORD>` | hasło trybu odzyskiwania AD |

---

## 1. Przygotowanie VM (Proxmox)

### Kreator tworzenia VM

#### General

| Pole | Wartość |
|-|-|
| VM ID | 210 |
| Name | WindowsServer |
| Start at boot | nie |

#### OS

| Pole | Wartość | Komentarz |
|-|-|-|
| Use CD/DVD disc image file | tak | |
| Storage | `<STORAGE>` | |
| ISO image | WinServer_2025.iso | |
| Guest OS: Type | Microsoft Windows | |
| Guest OS: Version | 11/2022/2025 | |
| Add additional drive for VirtIO drivers | tak | |
| ISO image (VirtIO) | virtio-win-0.1.302.iso | sterowniki dysku i sieci, Guest Agent |

#### System

| Pole | Wartość | Komentarz |
|-|-|-|
| Graphic card | Default | |
| Machine | q35 | w Proxmoxie jako `pc-q35-10.1` |
| SCSI Controller | VirtIO SCSI single | instalator wymaga sterownika `vioscsi` |
| Qemu Agent | tak | agent doinstalowuję w systemie |
| BIOS | OVMF (UEFI) | |
| Add EFI Disk | tak | `efitype=4m`, pre-enrolled keys |
| Add TPM | tak | v2.0 |

#### Disks

| Dysk | Bus/Device | Rozmiar | Opcje | Przeznaczenie |
|-|-|-|-|-|
| scsi0 | SCSI 0 | 40 GiB | IO thread | system |
| scsi1 | SCSI 1 | 8 GiB | IO thread, backup wyłączony | dane robocze (`F:`) |

#### CPU

| Pole | Wartość |
|-|-|
| Sockets | 1 |
| Cores | 2 |
| Type | x86-64-v2-AES |

#### Memory

| Pole | Wartość |
|-|-|
| Memory | 6144 MiB |
| Ballooning Device | wyłączony |
| Allow KSM | wyłączone |

#### Network

| Pole | Wartość |
|-|-|
| Bridge | `<BRIDGE>` |
| VLAN Tag | `<VLAN_TAG>` |
| Model | VirtIO (paravirtualized) |
| MAC address | `<MAC_ADDRESS>` |
| Firewall | tak |

### Zakładka Hardware

| Pozycja | Wartość |
|-|-|
| Memory | 6.00 GiB [balloon=0] [allow-ksm=0] |
| Processors | 2 (1 sockets, 2 cores) [x86-64-v2-AES] |
| BIOS | OVMF (UEFI) |
| Display | Default |
| Machine | pc-q35-10.1 |
| SCSI Controller | VirtIO SCSI single |
| CD/DVD Drive (ide0) | local:iso/virtio-win-0.1.302.iso, media=cdrom, size=856810K |
| CD/DVD Drive (ide2) | local:iso/WinServer_2025.iso, media=cdrom, size=7961286K |
| Hard Disk (scsi0) | `<STORAGE>`:vm-210-disk-1, iothread=1, size=40G |
| Hard Disk (scsi1) | `<STORAGE>`:vm-210-disk-2, backup=0, iothread=1, size=8G |
| Network Device (net0) | virtio=`<MAC_ADDRESS>`, bridge=`<BRIDGE>`, firewall=1, tag=`<VLAN_TAG>` |
| EFI Disk | `<STORAGE>`:vm-210-disk-0, efitype=4m, ms-cert=2023, pre-enrolled-keys=1, size=1M |
| TPM State | `<STORAGE>`:vm-210-disk-3, size=4M, version=v2.0 |

### Zakładka Options

| Opcja | Wartość |
|-|-|
| Name | WindowsServer |
| Start at boot | No |
| Start/Shutdown order | order=any |
| OS Type | Microsoft Windows 11/2022/2025 |
| Boot Order | ide2, ide0, scsi0, net0 |
| Use tablet for pointer | Yes |
| Hotplug | Disk, Network, USB |
| ACPI support | Yes |
| KVM hardware virtualization | Yes |
| Freeze CPU at startup | No |
| Use local time for RTC | Default (Enabled for Windows) |
| RTC start date | now |
| SMBIOS settings (type1) | uuid=`<VM_UUID>` |
| QEMU Guest Agent | Enabled |
| Protection | No |
| Spice Enhancements | none |
| VM State storage | Automatic |
| AMD SEV | Default (Disabled) |
| Intel TDX | Default (Disabled) |

### Sieć labu (Proxmox + OpenWRT)

Lab działa w osobnym VLAN-ie `<VLAN_TAG>`, który obsługuje OpenWRT (router jest VM w Proxmoxie).

**Proxmox**

- Bridge `<BRIDGE>`: VLAN aware włączone, pole VLAN IDs zostawione domyślne (`2-4094`).
- Karta VM `WindowsServer`: tag `<VLAN_TAG>`.
- Karta OpenWRT podpięta do `<BRIDGE>` bez tagu i bez pola Trunks (przepuszcza wszystkie VLAN-y).
- Kontrola: `bridge -c vlan show`. Port OpenWRT ma mieć `2-4094`, a port VM 210 `<VLAN_TAG> PVID Egress Untagged`.

**OpenWRT**

| Element | Ustawienie |
|-|-|
| Urządzenie | VLAN 802.1q `eth1.<VLAN_TAG>` na `eth1` |
| Interfejs `Test` | statyczny, `192.0.2.1`/24, bez serwera DHCP |
| Strefa firewalla `test` | Input: accept, Output: accept, Forward: reject |
| Forwarding z `test` | tylko do `wan` |
| Forwarding do `test` | z `lan` |

Efekt: maszyny w labie mają internet, widzą router, ale nie sięgają do Proxmoxa ani reszty sieci domowej. Z sieci domowej można wejść do labu.

---

## 2. Instalacja systemu

### 2.1. Start instalatora

1. Uruchom VM i w konsoli naciśnij dowolny klawisz przy „Press any key to boot from CD or DVD".
2. Wybierz język i układ klawiatury (Polish Programmers), potem „Install Windows Server".
3. Klucz produktu: „I don't have a product key" (wersja ewaluacyjna).
4. Edycja: **Windows Server 2025 Standard (Desktop Experience)**. Wersja bez Desktop Experience nie ma GUI.
5. Zaakceptuj licencję i wybierz „Custom: Install Windows only (advanced)".

### 2.2. Sterownik dysku

Lista dysków jest pusta, bo instalator nie zna kontrolera VirtIO SCSI.

1. „Load driver" → „Browse" → napęd z `virtio-win-0.1.302.iso`.
2. Ścieżka `vioscsi\2k25\amd64`, sterownik **Red Hat VirtIO SCSI pass-through controller**.
3. Na liście pojawiają się dwa dyski. Instalacja na dysku 40 GiB, dysku 8 GiB nie ruszam.

### 2.3. Pierwsze uruchomienie

Instalator sam restartuje maszynę. Przy restarcie nie naciskam klawisza w „Press any key", żeby system wstał z dysku zamiast ponownie z ISO. Potem ustawiam hasło lokalnego Administratora (`<ADMIN_PASSWORD>`) i loguję się (Ctrl+Alt+Del z menu „Send key" w konsoli Proxmoxa).

### 2.4. Sterowniki VirtIO w systemie

**GUI:**

1. Eksplorator plików → **This PC** → napęd z `virtio-win-0.1.302.iso`.
2. Uruchom `virtio-win-gt-x64.msi` → **Next** → w oknie „Custom Setup" zostaw wszystkie komponenty (sterowniki i **QEMU Guest Agent**, bez czerwonych krzyżyków) → **Install**.
3. Kontrola sterowników: **Device Manager** (`devmgmt.msc`): brak urządzeń z żółtym wykrzyknikiem, karta sieciowa to „Red Hat VirtIO Ethernet Adapter".
4. Kontrola agenta: **Services** (`services.msc`) → „QEMU Guest Agent" ze statusem Running. W Proxmoxie VM → **Summary** pokazuje IP maszyny.

Jeśli `Get-Service QEMU-GA` nie znajduje usługi, agent nie został zainstalowany: instaluję go osobno z `guest-agent\qemu-ga-x86_64.msi` na tym samym napędzie.

### 2.5. Konfiguracja bazowa

Ustawienia można zrobić w GUI albo komendami (poniżej oba warianty).

| Co | GUI | PowerShell |
|-|-|-|
| Nazwa komputera `DC01` | **Server Manager → Local Server →** kliknij nazwę komputera → **Change…** → Computer name → OK → restart (lub `sysdm.cpl`) | `Rename-Computer -NewName "DC01" -Restart` |
| Statyczny IP | `ncpa.cpl` → prawy przycisk na **Ethernet → Properties → Internet Protocol Version 4 (TCP/IPv4) → Properties → Use the following IP address** | `New-NetIPAddress ...` (niżej) |
| DNS | to samo okno: **Use the following DNS server addresses** | `Set-DnsClientServerAddress ...` (niżej) |
| Strefa czasowa | **Settings → Time & language → Date & time → Time zone** (Warszawa), lub `timedate.cpl` | `Set-TimeZone ...` |
| Aktualizacje | **Settings → Windows Update → Check for updates**, potem restart | |
| Dysk `F:` | `diskmgmt.msc` → prawy przycisk na „Disk 1" → **Online** → **Initialize Disk (GPT)** → prawy przycisk na nieprzydzielonym miejscu → **New Simple Volume** → litera `F:`, NTFS, etykieta „Dane" | `Initialize-Disk ...` (niżej) |

W oknie IPv4: adres `192.0.2.2`, maska `255.255.255.0`, brama `192.0.2.1`. **DNS do czasu instalacji AD DS ustawiam na bramę lub zewnętrzny resolver** (np. `1.1.1.1`). Dopiero po awansie na kontroler domeny DNS wskazuje na sam serwer, bo wcześniej nic na nim nie odpowiada na zapytania.

```powershell
Rename-Computer -NewName "DC01" -Restart
New-NetIPAddress -InterfaceAlias "Ethernet" -IPAddress "192.0.2.2" -PrefixLength 24 -DefaultGateway "192.0.2.1"
Set-DnsClientServerAddress -InterfaceAlias "Ethernet" -ServerAddresses "192.0.2.1","1.1.1.1"
Set-TimeZone -Id "Central European Standard Time"
Initialize-Disk -Number 1 -PartitionStyle GPT
New-Partition -DiskNumber 1 -UseMaximumSize -DriveLetter F | Format-Volume -FileSystem NTFS -NewFileSystemLabel "Dane"
```

### 2.6. Po instalacji

1. **Wyjęcie ISO (Proxmox GUI):** VM 210 → **Hardware** → zaznacz każdy z dwóch napędów CD/DVD (ide0, ide2) → **Edit** → **Do not use any media** → OK. Alternatywa: **Options → Boot Order** i ustawienie `scsi0` jako pierwszego.
2. **Guest Agent:** `services.msc` albo `Get-Service QEMU-GA` (Running).
3. **Snapshot (Proxmox GUI):** VM 210 → **Snapshots** → **Take Snapshot** → nazwa `po-instalacji`, **bez** zaznaczenia „Include RAM" → Take Snapshot. Do niego wracam przed instalacją AD DS (**Snapshots →** zaznacz snapshot **→ Rollback**).

### 2.7. Weryfikacja

```powershell
hostname                       # DC01
ipconfig /all                  # statyczny IP, brama, DNS
Test-NetConnection 1.1.1.1     # internet z labu
Get-Volume                     # C: i F:
```

---

## 3. Active Directory: domena i DNS

Domena w labie jest fikcyjna: `ad.lab.test` (NetBIOS `LAB`). TLD `.test` jest zarezerwowana na testy, więc nie koliduje z prawdziwymi domenami.

W tej sekcji najczęściej korzystam z dwóch narzędzi, otwieranych z **Server Manager → Tools**:

- **DNS** (Menedżer DNS): strefy, rekordy, forwardery.
- **Active Directory Users and Computers**: użytkownicy, grupy, komputery, OU.

### 3.1. Przed awansem

1. Snapshot `po-instalacji` (Proxmox → VM 210 → Snapshots, bez RAM), jeśli nie zrobiony w 2.6.
2. Weryfikacja: `hostname` zwraca `DC01`, statyczny IP, brama i DNS (zewnętrzny resolver) są ustawione, internet działa.

### 3.2. Rola AD DS i awans do kontrolera domeny

**GUI (Server Manager):**

1. **Manage → Add Roles and Features** → Next do kroku „Server Roles" → zaznacz **Active Directory Domain Services** → **Add Features** → Next do końca → **Install**.
2. Po instalacji w Server Managerze, przy ikonie powiadomień (flaga z żółtym trójkątem), kliknij **Promote this server to a domain controller**.
3. Kreator awansu:
   - **Deployment Configuration:** Add a new forest, Root domain name: `ad.lab.test`.
   - **Domain Controller Options:** poziomy funkcjonalne zostaw domyślne, zaznaczone **DNS server** i **Global Catalog**, wpisz hasło DSRM (`<DSRM_PASSWORD>`).
   - **DNS Options:** pojawia się ostrzeżenie „A delegation for this DNS server cannot be created…". W labie jest normalne: nie ma strefy nadrzędnej `lab.test`, więc delegacji nie utworzy. Ignoruję.
   - **Additional Options:** NetBIOS name `LAB`.
   - **Paths:** domyślne.
   - **Review Options:** kliknij **View script** i zapisz komendę do runbooka (to odpowiednik komendy niżej).
   - **Prerequisites Check:** wszystkie testy zielone → **Install**.
4. Serwer restartuje się sam. Po restarcie logowanie jako `LAB\Administrator`.

**PowerShell:**

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSForest -DomainName "ad.lab.test" -DomainNetbiosName "LAB" -InstallDns
```

- `-DomainName` to nazwa DNS lasu i domeny głównej, `-DomainNetbiosName` to nazwa do logowania w formacie `LAB\użytkownik`.
- Komenda prosi o hasło DSRM (tryb odzyskiwania usług katalogowych), zapisane poza repo jako `<DSRM_PASSWORD>`.

### 3.3. DNS po awansie

**1. DNS karty sieciowej na sam serwer**

`ncpa.cpl` → Ethernet → Properties → IPv4 → Properties → Preferred DNS server: `127.0.0.1` lub `192.0.2.2`. Wcześniej wskazywał zewnętrzny resolver.

**2. Forwarder (dostęp do nazw z internetu)**

- **GUI:** Server Manager → **Tools → DNS** → prawy przycisk na `DC01` → **Properties** → zakładka **Forwarders** → **Edit…** → wpisz `192.0.2.1` → OK → OK.
- Napis „Unable to resolve" przy adresie forwardera to tylko brak PTR dla routera i nie wpływa na działanie.
- **PowerShell:**

  ```powershell
  Set-DnsServerForwarder -IPAddress "192.0.2.1"
  ```

  Podgląd: `Get-DnsServerForwarder`.

**3. Strefa odwrotna i rekord PTR dla DC01**

- **GUI:** Menedżer DNS → rozwiń `DC01` → prawy przycisk na **Reverse Lookup Zones** → **New Zone…** → kreator:
  - Zone Type: **Primary zone**, zaznaczone „Store the zone in Active Directory",
  - Replication Scope: „To all DNS servers running on domain controllers in this domain",
  - **IPv4 Reverse Lookup Zone**,
  - Network ID: trzy pierwsze oktety podsieci (dla `192.0.2.0/24` wpisuję `192.0.2`); nazwa strefy powstaje automatycznie (`2.0.192.in-addr.arpa`),
  - Dynamic Updates: **Allow only secure dynamic updates**,
  - Finish.
- **PowerShell:**

  ```powershell
  Add-DnsServerPrimaryZone -NetworkId "192.0.2.0/24" -ReplicationScope Domain
  ```

  `-NetworkId` to adres sieci w notacji CIDR (np. `192.0.2.0/24`), a nie adres serwera.
- **Rekord PTR:** zwykle tworzy się sam po `ipconfig /registerdns` i `nltest /dsregdns` (odśwież widok, F5). Ręcznie w GUI: Menedżer DNS → Reverse Lookup Zones → strefa odwrotna → prawy przycisk na pustym miejscu → **New Pointer (PTR)…** → Host IP Address: dopisz ostatni oktet adresu DC01 do podpowiedzianego początku (pole „Fully qualified domain name" pokaże nazwę wpisu) → Host name: **Browse…** → rekord `dc01` w `ad.lab.test` (lub wpisz `dc01.ad.lab.test`) → OK. Alternatywa: w strefie forward dwukrotnie kliknij rekord `dc01` i zaznacz „Update associated pointer (PTR) record" (działa tylko, gdy strefa odwrotna już istnieje).
- **Test:** `nslookup 192.0.2.2` zwraca `dc01.ad.lab.test`.

### 3.4. Weryfikacja

**Komendy:**

```powershell
dcdiag
Get-ADDomain
Get-Service ADWS, DNS, Netlogon, KDC
nslookup ad.lab.test
nslookup -type=SRV _ldap._tcp.dc._msdcs.ad.lab.test
Get-DnsServerZone
netdom query fsmo
w32tm /query /status
```

| Komenda | Co sprawdza |
|-|-|
| `dcdiag` | ogólny stan kontrolera domeny |
| `Get-ADDomain` | nazwa domeny, tryb funkcjonalny, kontrolery |
| `Get-Service ADWS, DNS, Netlogon, KDC` | kluczowe usługi AD działają |
| `nslookup ad.lab.test` | DNS odpowiada na nazwę domeny |
| `nslookup -type=SRV ...` | rekordy SRV, po których klient znajduje DC |
| `Get-DnsServerZone` | strefy DNS, w tym `_msdcs` |
| `netdom query fsmo` | który DC pełni role FSMO (przy jednym DC wszystkie) |
| `w32tm /query /status` | źródło czasu, ważne dla Kerberos |

**To samo w GUI:**

| Co | Gdzie |
|-|-|
| Kontroler domeny w AD | Server Manager → Tools → **Active Directory Users and Computers** → `ad.lab.test` → OU **Domain Controllers** → widać `DC01` |
| Role FSMO | w ADUC prawy przycisk na `ad.lab.test` → **Operations Masters…** (zakładki RID, PDC, Infrastructure) |
| Strefy DNS | Menedżer DNS → **Forward Lookup Zones**: `ad.lab.test` i `_msdcs.ad.lab.test`; w środku foldery `_tcp`, `_udp`, `_sites` z rekordami SRV |
| Zdarzenia | Server Manager → Tools → **Event Viewer** → Applications and Services Logs → **Directory Service** i **DNS Server** |
| Usługi | `services.msc`: Active Directory Domain Services, DNS Server, Kerberos Key Distribution Center, Netlogon |

### 3.5. Snapshot i odtworzenie

1. **Snapshot (Proxmox GUI):** VM 210 → **Snapshots** → **Take Snapshot** → nazwa `po-ad-ds`, bez RAM.
2. **Odtworzenie z pamięci:** Snapshots → zaznacz `po-instalacji` → **Rollback**, a potem budowa domeny od nowa bez patrzenia w komendy. Notatki z miejsc, w których coś się nie udało, trafiają do dziennika w sekcji 12.

### 3.6. Break & fix do tej sekcji

Ćwiczenia BF-01 i BF-02 (pełna tabela w sekcji 12):

- Zatrzymanie usługi DNS: `services.msc` → **DNS Server** → Stop (lub `Stop-Service DNS`). Sprawdzam, co przestaje działać (logowanie, `nslookup`, rekordy SRV), i zapisuję w dzienniku.
- Zmiana DNS karty na zewnętrzny resolver: jak objawia się brak rekordów SRV.

---

## 4. DHCP

DHCP na DC01 obsługuje podsieć labu (`192.0.2.0/24`). W OpenWRT na interfejsie `Test` nie ma serwera DHCP, więc nic nie koliduje. Klienci (WIN11-01) dostają adres, bramę i DNS z DC01.

### 4.1. Założenia

| Parametr | Wartość |
|-|-|
| Zakres (scope) | `192.0.2.100` - `192.0.2.200`, maska `255.255.255.0` (/24) |
| Brama (opcja 003 Router) | `192.0.2.1` (OpenWRT) |
| DNS (opcja 006) | `192.0.2.2` (DC01) |
| Domena DNS (opcja 015) | `ad.lab.test` |
| Czas dzierżawy | 1 dzień (w labie szybciej widać odnawianie) |
| Adresy statyczne | `192.0.2.1` - `192.0.2.99` poza zakresem (router, DC01, serwery) |
| Rezerwacja | `192.0.2.150` dla WIN11-01 (po adresie MAC `<MAC_ADDRESS>`) |

### 4.2. Instalacja roli i autoryzacja w AD

**GUI (Server Manager):**

1. **Manage → Add Roles and Features** → Next do kroku „Server Roles" → zaznacz **DHCP Server** → **Add Features** → Next do końca → **Install**.
2. Po instalacji przy ikonie powiadomień (flaga z żółtym trójkątem) kliknij **Complete DHCP configuration**.
3. Kreator: opis → **Authorization**: „Use the following user's credentials" (`LAB\Administrator`) → **Commit** → Close. Kreator tworzy grupy zabezpieczeń `DHCP Administrators` i `DHCP Users` oraz autoryzuje serwer w AD.
4. Kontrola: Server Manager → **Tools → DHCP** → prawy przycisk na `dc01.ad.lab.test` → **Manage authorized servers…** (DC01 na liście). Węzeł `DC01` w drzewie ma zieloną strzałkę, jeśli jest autoryzowany i działa.

**PowerShell:**

```powershell
Install-WindowsFeature DHCP -IncludeManagementTools
Add-DhcpServerSecurityGroup
Add-DhcpServerInDC -DnsName "dc01.ad.lab.test" -IPAddress 192.0.2.2
Restart-Service DHCPServer
```

### 4.3. Zakres (scope) i opcje

**GUI (Menedżer DHCP):**

1. Server Manager → **Tools → DHCP** → rozwiń `dc01.ad.lab.test` → prawy przycisk na **IPv4** → **New Scope…** → Next.
2. **Scope Name:** `Lab`, opis dowolny.
3. **IP Address Range:** Start `192.0.2.100`, End `192.0.2.200`, Length `24` (maska `255.255.255.0`).
4. **Add Exclusions and Delay:** bez wyłączeń (adresy statyczne są poza zakresem).
5. **Lease Duration:** 1 dzień.
6. **Configure DHCP Options:** „Yes, I want to configure these options now":
   - **Router (Default Gateway):** `192.0.2.1` → Add,
   - **Domain Name and DNS Servers:** Parent domain `ad.lab.test`, DNS server `192.0.2.2` → Add (kreator może zgłosić błąd walidacji, jeśli serwer jeszcze nie odpowiada; potwierdź, że DNS działa),
   - **WINS:** puste.
7. **Activate Scope:** „Yes, I want to activate this scope now" → Finish.

**PowerShell:**

```powershell
Add-DhcpServerv4Scope -Name "Lab" -StartRange 192.0.2.100 -EndRange 192.0.2.200 -SubnetMask 255.255.255.0 -LeaseDuration 1.00:00:00 -State Active
Set-DhcpServerv4OptionValue -ScopeId 192.0.2.0 -Router 192.0.2.1 -DnsServer 192.0.2.2 -DnsDomain "ad.lab.test"
```

### 4.4. Rezerwacja

Rezerwacja przypisuje stały adres konkretnemu urządzeniu na podstawie MAC. Adres MAC klienta znam dopiero po utworzeniu jego VM (Proxmox → Hardware → Network Device), więc rezerwację dodaję po kroku 5.1.

**GUI:** w Menedżerze DHCP: **IPv4 → Scope [192.0.2.0] Lab → Reservations** → prawy przycisk → **New Reservation…**

- **Reservation name:** `WIN11-01`
- **IP address:** `192.0.2.150`
- **MAC address:** 12 cyfr szesnastkowych bez separatorów (format `AABBCCDDEEFF`) albo z myślnikami (`AA-BB-CC-DD-EE-FF`). Z dwukropkami konsola pokazuje ostrzeżenie o niepoprawnym identyfikatorze i rezerwacja nie zadziała. Wartość: `<MAC_ADDRESS>`.
- **Supported types:** Both → Add → Close.

**PowerShell:**

```powershell
Add-DhcpServerv4Reservation -ScopeId 192.0.2.0 -IPAddress 192.0.2.150 -ClientId "<MAC_ADDRESS>" -Name "WIN11-01"
```

### 4.5. Weryfikacja

```powershell
Get-DhcpServerInDC
Get-DhcpServerv4Scope
Get-DhcpServerv4OptionValue -ScopeId 192.0.2.0
Get-DhcpServerv4Lease -ScopeId 192.0.2.0
```

| Komenda | Co sprawdza |
|-|-|
| `Get-DhcpServerInDC` | DC01 jest autoryzowany w AD |
| `Get-DhcpServerv4Scope` | zakres istnieje i ma stan Active |
| `Get-DhcpServerv4OptionValue` | opcje: brama, DNS, domena |
| `Get-DhcpServerv4Lease` | aktualne dzierżawy (po podłączeniu klienta) |

W GUI: Menedżer DHCP → Scope → **Address Leases** (dzierżawy), **Scope Options** (opcje), **Reservations**. Test od strony klienta (`ipconfig /renew`, `ipconfig /all`: adres z zakresu, brama, DNS `192.0.2.2`, sufiks `ad.lab.test`) robię po utworzeniu WIN11-01 w sekcji 5.

### 4.6. Snapshot

Proxmox → VM 210 → **Snapshots → Take Snapshot** → `po-dhcp`, bez RAM.

### 4.7. Break & fix do tej sekcji

Ćwiczenia BF-03, BF-04 i BF-05 (pełna tabela w sekcji 12):

- Zatrzymanie usługi DHCP (`Stop-Service DHCPServer`): klient dostaje adres z puli APIPA `169.254.x.x`.
- Włączenie drugiego serwera DHCP na `Test` w OpenWRT (rogue DHCP): który adres dostaje klient, dlaczego (kto odpowie pierwszy) i jak to wykryć (`ipconfig /all`, pole „DHCP Server").
- Rezerwacja z błędnym MAC: klient dostaje adres z puli zamiast zarezerwowanego.

### 4.8. Pytania do powtórki

1. Po co autoryzacja serwera DHCP w AD?
2. Co robi klient, gdy żaden serwer DHCP nie odpowiada?
3. Czym różni się rezerwacja od adresu statycznego ustawionego na hoście?
4. Które opcje DHCP są niezbędne, żeby klient mógł dołączyć do domeny?

---

## 5. Klient Windows 11 i dołączenie do domeny

### 5.1. VM klienta (Proxmox)

Konfiguracja analogiczna do serwera, z mniejszymi zasobami. Windows 11 wymaga UEFI i TPM 2.0.

| Pole | Wartość | Komentarz |
|-|-|-|
| VM ID / Name | 211 / WIN11-01 | |
| ISO systemu | Win11.iso | edycja **Pro** lub Enterprise (Home nie dołączy do domeny) |
| Guest OS | Microsoft Windows, 11/2022/2025 | |
| VirtIO drivers ISO | virtio-win-0.1.302.iso | |
| Machine / BIOS | q35 / OVMF (UEFI) | |
| EFI Disk, TPM | tak, TPM v2.0 | wymóg Windows 11 |
| SCSI Controller | VirtIO SCSI single | |
| Qemu Agent | tak | |
| Dysk | 64 GiB, SCSI, IO thread | |
| CPU | 1 socket, 2 cores, x86-64-v2-AES | |
| Memory | 4096 MiB, balloon wyłączony | |
| Network | VirtIO, bridge `<BRIDGE>`, tag `<VLAN_TAG>`, firewall tak | MAC: `<MAC_ADDRESS>` |

Po utworzeniu: zapisz MAC karty (Hardware → Network Device) i dodaj rezerwację DHCP z sekcji 4.4 (`192.0.2.150`).

### 5.2. Instalacja Windows 11

1. Start VM, „Press any key to boot from CD or DVD", język i klawiatura, **Install now**, „I don't have a product key".
2. Edycja: **Windows 11 Pro**.
3. „Custom: Install Windows only". Lista dysków jest pusta: **Load driver** → napęd VirtIO → `vioscsi\w11\amd64` → sterownik VirtIO SCSI. Instalacja na dysku 64 GiB.
4. Po restarcie nie naciskaj klawisza przy „Press any key". Potem wyjmij ISO (Hardware → CD/DVD → Do not use any media).
5. Ekran pierwszej konfiguracji (OOBE): wybierz opcję pracy lub szkoły i **Sign-in options → Domain join instead** (dostępne w Pro). Tworzy się lokalne konto, bez konta Microsoft. Jeśli opcji brak (zależnie od wersji), alternatywa: w OOBE `Shift+F10` i komenda `start ms-cxh:localonly`.
6. Po wejściu na pulpit zainstaluj `virtio-win-gt-x64.msi` z napędu VirtIO (sterowniki, w tym sieć, i QEMU Guest Agent), jak w sekcji 2.4.
7. Nazwa komputera: Settings → System → About → **Rename this PC** → `WIN11-01` → restart. PowerShell: `Rename-Computer -NewName "WIN11-01" -Restart`.
8. Snapshot `po-instalacji-klient` (Proxmox → Snapshots, bez RAM).

### 5.3. Sieć klienta (DHCP z DC01)

Karta ma być na DHCP (domyślnie). Sprawdź:

```powershell
ipconfig /renew
ipconfig /all
```

Oczekiwany wynik:
- adres z zakresu (`192.0.2.150` po rezerwacji, w przeciwnym razie `.100`-`.200`),
- brama `192.0.2.1`,
- DNS `192.0.2.2`, **DHCP Server** `192.0.2.2`,
- sufiks DNS `ad.lab.test`.

Jeśli DNS to inny adres (np. router), klient nie znajdzie domeny: sprawdź opcje zakresu w DHCP i czy w OpenWRT nie działa drugi DHCP.

Test dostępu do domeny:

```powershell
nslookup ad.lab.test
ping dc01.ad.lab.test
Test-NetConnection dc01.ad.lab.test -Port 389
```

### 5.4. Dołączenie do domeny

**GUI:**

1. Settings → System → About → **Domain or workgroup** (lub `sysdm.cpl`) → zakładka **Computer Name** → **Change…**
2. **Member of → Domain:** `ad.lab.test` → OK.
3. Okno logowania: `LAB\Administrator` i jego hasło (konto z prawem dołączania komputerów).
4. Komunikat „Welcome to the ad.lab.test domain" → OK → **Restart**.

Alternatywa: Settings → Accounts → **Access work or school** → Connect → „Join this device to a local Active Directory domain".

**PowerShell:**

```powershell
Add-Computer -DomainName "ad.lab.test" -Credential "LAB\Administrator" -Restart
```

### 5.5. Pierwsze logowanie i weryfikacja

1. Na ekranie logowania wybierz **Other user** i zaloguj się jako `LAB\Administrator` (konta zwykłych użytkowników powstaną w sekcji 6).
2. Na kliencie:

   ```powershell
   whoami
   echo %USERDOMAIN%
   nltest /dsgetdc:ad.lab.test
   Test-ComputerSecureChannel
   gpresult /r
   ```

3. Na DC01:
   - **Active Directory Users and Computers** → `ad.lab.test` → kontener **Computers** → obiekt `WIN11-01` (nowe komputery trafiają tu, przenoszenie do OU w sekcji 6),
   - **DNS** → Forward Lookup Zones → `ad.lab.test` → rekord `win11-01`,
   - **DHCP** → Scope → **Address Leases** → dzierżawa z nazwą hosta.

| Komenda | Co sprawdza |
|-|-|
| `whoami` | zalogowany jako `lab\administrator` |
| `echo %USERDOMAIN%` | nazwa domeny NetBIOS (`LAB`) |
| `nltest /dsgetdc:ad.lab.test` | klient znajduje kontroler domeny |
| `Test-ComputerSecureChannel` | zaufanie komputer-domena działa (`True`) |
| `gpresult /r` | zastosowane GPO (na razie tylko domyślne) |

### 5.6. Snapshot

Proxmox → VM klienta → **Snapshots → Take Snapshot** → `po-join`, bez RAM. Snapshot serwera: `po-klient`.

### 5.7. Break & fix do tej sekcji

Ćwiczenia BF-06, BF-07 i BF-08 (pełna tabela w sekcji 12):

- DNS klienta na `1.1.1.1`: dołączenie kończy się błędem „An Active Directory Domain Controller could not be contacted". Przyczyna: brak rekordów SRV.
- Skasowanie obiektu `WIN11-01` w ADUC: logowanie kontem domenowym pokazuje błąd zaufania („The trust relationship between this workstation and the primary domain failed").
- Rozjechany czas klienta względem DC: błędy Kerberos przy logowaniu.

### 5.8. Pytania do powtórki

1. Co dokładnie dzieje się przy dołączeniu komputera do domeny (obiekt w AD, wspólny sekret)?
2. Czemu klient musi mieć DNS wskazujący na DC, a nie na router?
3. Jak klient znajduje kontroler domeny (rekordy SRV)?
4. Gdzie w AD trafiają nowo dołączone komputery i dlaczego warto je przenieść do OU?

---

## 6. Struktura AD: OU, użytkownicy, grupy

### 6.1. Założenia

Nazwy obiektów AD zapisuję bez polskich znaków (łatwiejsze skrypty i logowanie).

```
ad.lab.test
└── Firma
    ├── Uzytkownicy
    │   ├── IT
    │   ├── Ksiegowosc
    │   └── Sprzedaz
    ├── Komputery
    ├── Grupy
    └── Serwery
```

Grupy według modelu **AGDLP** (Account → Global → Domain Local → Permission):

| Typ | Nazwa | Rola |
|-|-|-|
| Globalna (role) | `GG_IT`, `GG_Ksiegowosc`, `GG_Sprzedaz` | członkowie działów |
| Globalna (rola) | `GG_Helpdesk` | delegowane resetowanie haseł |
| Lokalna domeny (zasoby) | `DL_Dane_Lista` | wejście do `F:\Dane` (tylko listowanie) |
| Lokalna domeny (zasoby) | `DL_Dane_IT`, `DL_Dane_Ksiegowosc`, `DL_Dane_Sprzedaz` | zapis do folderów działów |
| Lokalna domeny (zasoby) | `DL_Dane_Wspolny` | zapis do folderu wspólnego |

Zasada: konta wchodzą do grup globalnych, grupy globalne do grup lokalnych domeny, a uprawnienia (NTFS) nadaję tylko grupom lokalnym domeny.

### 6.2. Jednostki organizacyjne (OU)

**GUI:** Server Manager → Tools → **Active Directory Users and Computers** (ADUC) → prawy przycisk na `ad.lab.test` → **New → Organizational Unit** → nazwa `Firma` (zaznaczone „Protect container from accidental deletion"). Potem prawy przycisk na `Firma` → New → Organizational Unit dla `Uzytkownicy`, `Komputery`, `Grupy`, `Serwery`, a w `Uzytkownicy` dla `IT`, `Ksiegowosc`, `Sprzedaz`. Żeby zobaczyć zakładki obiektów (Security), włącz **View → Advanced Features**.

**PowerShell:**

```powershell
$base = "DC=ad,DC=lab,DC=test"
New-ADOrganizationalUnit -Name "Firma" -Path $base
"Uzytkownicy","Komputery","Grupy","Serwery" | ForEach-Object { New-ADOrganizationalUnit -Name $_ -Path "OU=Firma,$base" }
"IT","Ksiegowosc","Sprzedaz" | ForEach-Object { New-ADOrganizationalUnit -Name $_ -Path "OU=Uzytkownicy,OU=Firma,$base" }
```

### 6.3. Użytkownicy

**GUI:** ADUC → OU działu → prawy przycisk → **New → User** → imię, nazwisko, **User logon name** (np. `jkowalski`) → Next → hasło początkowe, zaznacz **User must change password at next logon** → Finish.

**PowerShell, import z CSV.** Plik `users.example.csv` (tylko fikcyjne dane):

```
Imie,Nazwisko,Login,Dzial
Jan,Kowalski,jkowalski,IT
Marek,Zielinski,mzielinski,IT
Anna,Nowak,anowak,Ksiegowosc
Ewa,Mazur,emazur,Ksiegowosc
Piotr,Wisniewski,pwisniewski,Sprzedaz
Kasia,Lewandowska,klewandowska,Sprzedaz
```

```powershell
$pw = Read-Host "Haslo poczatkowe" -AsSecureString
Import-Csv .\users.example.csv | ForEach-Object {
    New-ADUser -Name "$($_.Imie) $($_.Nazwisko)" -GivenName $_.Imie -Surname $_.Nazwisko `
        -SamAccountName $_.Login -UserPrincipalName "$($_.Login)@ad.lab.test" `
        -Path "OU=$($_.Dzial),OU=Uzytkownicy,OU=Firma,DC=ad,DC=lab,DC=test" `
        -AccountPassword $pw -ChangePasswordAtLogon $true -Enabled $true
}
```

Hasło początkowe wpisuję interaktywnie i nie zapisuję w skrypcie ani w repo. Musi spełniać domyślną politykę (złożoność).

### 6.4. Grupy i członkostwo (AGDLP)

**GUI:** ADUC → OU `Grupy` → prawy przycisk → **New → Group** → nazwa, **Group scope** (Global albo Domain local), **Group type: Security**. Członków dodajesz we właściwościach grupy → zakładka **Members** → Add.

**PowerShell:**

```powershell
$grp = "OU=Grupy,OU=Firma,DC=ad,DC=lab,DC=test"
"GG_IT","GG_Ksiegowosc","GG_Sprzedaz","GG_Helpdesk" | ForEach-Object {
    New-ADGroup -Name $_ -GroupScope Global -GroupCategory Security -Path $grp }
"DL_Dane_Lista","DL_Dane_IT","DL_Dane_Ksiegowosc","DL_Dane_Sprzedaz","DL_Dane_Wspolny" | ForEach-Object {
    New-ADGroup -Name $_ -GroupScope DomainLocal -GroupCategory Security -Path $grp }

foreach ($d in "IT","Ksiegowosc","Sprzedaz") {
    Get-ADUser -SearchBase "OU=$d,OU=Uzytkownicy,OU=Firma,DC=ad,DC=lab,DC=test" -Filter * |
        ForEach-Object { Add-ADGroupMember -Identity "GG_$d" -Members $_ }
    Add-ADGroupMember -Identity "DL_Dane_${d}" -Members "GG_$d"
    Add-ADGroupMember -Identity "DL_Dane_Wspolny" -Members "GG_$d"
    Add-ADGroupMember -Identity "DL_Dane_Lista" -Members "GG_$d"
}
Add-ADGroupMember -Identity "GG_Helpdesk" -Members "mzielinski"
```

Zmiany w członkostwie grup zaczynają działać w sesji użytkownika po ponownym zalogowaniu (token dostępu odświeża się przy logowaniu).

### 6.5. Delegowanie uprawnień (helpdesk)

Cel: członkowie `GG_Helpdesk` resetują hasła tylko w OU `Sprzedaz`.

**GUI:** ADUC → prawy przycisk na OU `Sprzedaz` → **Delegate Control…** → Next → **Add** → `GG_Helpdesk` → Next → zaznacz **Reset user passwords and force password change at next logon** → Finish. Podgląd: właściwości OU → Security → Advanced (przy włączonym Advanced Features).

Test: na WIN11-01 zainstaluj narzędzia RSAT (Settings → System → Optional features → **RSAT: Active Directory Domain Services and Lightweight Directory Services Tools**, albo `Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0`), zaloguj się jako członek `GG_Helpdesk`, otwórz ADUC i zresetuj hasło użytkownika w `Sprzedaz` (działa) oraz w `Ksiegowosc` (odmowa dostępu).

### 6.6. Komputery: przeniesienie WIN11-01 do OU

**GUI:** ADUC → kontener **Computers** → prawy przycisk na `WIN11-01` → **Move…** → `Firma` → `Komputery` → OK.

**PowerShell:**

```powershell
Move-ADObject -Identity (Get-ADComputer WIN11-01).DistinguishedName -TargetPath "OU=Komputery,OU=Firma,DC=ad,DC=lab,DC=test"
redircmp "OU=Komputery,OU=Firma,DC=ad,DC=lab,DC=test"
```

`redircmp` ustawia domyślny kontener dla nowych komputerów, więc kolejne dołączane maszyny trafią od razu do `Komputery`, a nie do kontenera `Computers` (do którego nie da się podpiąć GPO).

### 6.7. Weryfikacja

```powershell
Get-ADOrganizationalUnit -Filter * | Select-Object Name, DistinguishedName
Get-ADUser -Filter * -SearchBase "OU=Uzytkownicy,OU=Firma,DC=ad,DC=lab,DC=test" | Select-Object Name, SamAccountName, Enabled
Get-ADGroupMember -Identity "DL_Dane_Wspolny"
Get-ADComputer WIN11-01 | Select-Object Name, DistinguishedName
```

Na kliencie: wyloguj się, zaloguj jako `LAB\jkowalski` (system wymusi zmianę hasła) i sprawdź `whoami /groups` (grupy `GG_IT`, `DL_...` widoczne w tokenie).

### 6.8. Snapshot

Proxmox → VM 210 i VM klienta → **Snapshots → Take Snapshot** → `po-ou-uzytkownicy`, bez RAM.

### 6.9. Pytania do powtórki

1. Czym różni się OU od grupy i do czego służy każda z nich?
2. Co oznaczają litery AGDLP i dlaczego uprawnień nie nadaje się użytkownikom bezpośrednio?
3. Co robi delegowanie uprawnień i czym jest lepsze od dodania użytkownika do Domain Admins?
4. Dlaczego nowe komputery warto kierować do OU `Komputery` (`redircmp`)?

Ćwiczenia break & fix do tej sekcji: BF-09, BF-10, BF-11 (sekcja 12).

---

## 7. Udział plikowy i uprawnienia NTFS

### 7.1. Założenia

| Element | Wartość |
|-|-|
| Folder główny | `F:\Dane` (udostępniony jako `Dane`) |
| Podfoldery | `IT`, `Ksiegowosc`, `Sprzedaz`, `Wspolny` |
| Uprawnienia share | `Authenticated Users`: Full Control |
| Uprawnienia NTFS | wyłącznie grupy lokalne domeny `DL_Dane_*` (AGDLP) |
| Wyliczanie | Access-Based Enumeration: użytkownik widzi tylko to, do czego ma dostęp |

Zasada: uprawnienia share są szerokie, a faktyczne ograniczenia stawiam przez NTFS. Efektywne uprawnienia to **bardziej restrykcyjne z obu**.

### 7.2. Rola i struktura folderów

```powershell
Install-WindowsFeature FS-FileServer
New-Item -ItemType Directory -Path "F:\Dane\IT","F:\Dane\Ksiegowosc","F:\Dane\Sprzedaz","F:\Dane\Wspolny"
```

### 7.3. Udział (share)

**GUI:** Server Manager → **File and Storage Services → Shares → TASKS → New Share…** → **SMB Share - Quick** → serwer `DC01`, **Type a custom path** → `F:\Dane` → nazwa `Dane` → w Settings zaznacz **Enable access-based enumeration** → Permissions → **Customize permissions… → Share** → dodaj `Authenticated Users` (Full Control), usuń `Everyone` → Create.

**PowerShell:**

```powershell
New-SmbShare -Name "Dane" -Path "F:\Dane" -FullAccess "Authenticated Users" -FolderEnumerationMode AccessBased
```

### 7.4. Uprawnienia NTFS

**GUI (przykład `F:\Dane`):** Eksplorator → prawy przycisk na folderze → **Properties → Security → Advanced** → **Disable inheritance** → „Convert inherited permissions into explicit permissions" → usuń wpisy `Users` i `Authenticated Users` → **Add** → **Select a principal** `DL_Dane_Lista` → Type: Allow, **Applies to: This folder only**, uprawnienie **Read & execute** → OK. Dla `F:\Dane\IT`: **Add** → `DL_Dane_IT` → Applies to: **This folder, subfolders and files**, **Modify**. Analogicznie dla pozostałych folderów.

**PowerShell (icacls):**

```powershell
icacls F:\Dane /inheritance:d
icacls F:\Dane /remove "BUILTIN\Users" "NT AUTHORITY\Authenticated Users"
icacls F:\Dane /grant "LAB\DL_Dane_Lista:(RX)"
foreach ($d in "IT","Ksiegowosc","Sprzedaz") {
    icacls "F:\Dane\$d" /grant "LAB\DL_Dane_${d}:(OI)(CI)M"
}
icacls F:\Dane\Wspolny /grant "LAB\DL_Dane_Wspolny:(OI)(CI)M"
```

Wpis `(RX)` bez flag `(OI)(CI)` oznacza „tylko ten folder". Dzięki temu użytkownik może wejść do `F:\Dane`, ale podfoldery dziedziczą tylko uprawnienia Administratorów i SYSTEM.

Ćwiczenie z dziedziczeniem: podfolder `F:\Dane\Wspolny\Archiwum` z wyłączonym dziedziczeniem i uprawnieniem tylko **Read** dla `DL_Dane_Wspolny`.

### 7.5. Weryfikacja

- **Efektywne uprawnienia (GUI):** właściwości folderu → Security → **Advanced → Effective Access** → **Select a user** (np. `jkowalski`) → **View effective access**.
- **Komendy:**

  ```powershell
  Get-SmbShare -Name Dane
  Get-SmbShareAccess -Name Dane
  icacls F:\Dane\IT
  ```

- **Test z klienta (WIN11-01, zalogowany jako użytkownik działu):** `\\dc01\Dane` pokazuje tylko dozwolone foldery (ABE), zapis w własnym folderze i w `Wspolny` działa, w cudzym dziale brak dostępu. Test powtórz dla użytkowników z innych działów.

### 7.6. Dodatki

- **Kopie w tle:** Eksplorator → `F:` → Properties → zakładka **Shadow Copies** → zaznacz `F:` → **Enable** (harmonogram) → **Create Now**. Klient: właściwości pliku → **Previous Versions**. Komenda: `vssadmin create shadow /for=F:`.
- **FSRM (kwoty i filtrowanie plików):** `Install-WindowsFeature FS-Resource-Manager -IncludeManagementTools`. Server Manager → Tools → **File Server Resource Manager** → **Quota Management → Quotas → Create Quota…** → ścieżka `F:\Dane\Sprzedaz`, szablon (np. 100 MB Limit) → Create. **File Screening Management** pozwala blokować typy plików (np. `*.mp3`).

### 7.7. Snapshot

Proxmox → VM 210 → **Snapshots → Take Snapshot** → `po-udzial`, bez RAM.

### 7.8. Pytania do powtórki

1. Jak liczą się efektywne uprawnienia, gdy share ma Read, a NTFS Modify (i odwrotnie)?
2. Co daje wyłączenie dziedziczenia i czym różni się „Convert" od „Remove"?
3. Po co ABE (Access-Based Enumeration) i gdzie się go włącza?
4. Dlaczego uprawnienia NTFS nadaję grupom `DL_`, a nie `GG_` lub użytkownikom?

Ćwiczenia break & fix do tej sekcji: BF-12, BF-13, BF-14, BF-15 (sekcja 12).

---

## 8. Polityki grup (GPO)

### 8.1. Narzędzie i konwencja

Server Manager → Tools → **Group Policy Management** (`gpmc.msc`) → Forest → Domains → `ad.lab.test`.

- Nowe GPO podpinam od razu do OU: prawy przycisk na OU → **Create a GPO in this domain, and Link it here…**
- Edycja: prawy przycisk na GPO → **Edit…**
- Nazwy: `U-…` (ustawienia użytkownika), `C-…` (ustawienia komputera).
- Domyślnych polityk (`Default Domain Policy`, `Default Domain Controllers Policy`) używam tylko do polityki haseł i konta, nic innego tam nie dodaję.

### 8.2. GPO 1: polityka haseł i blokady konta

**Domena (Default Domain Policy):** GPMC → prawy przycisk na **Default Domain Policy** → **Edit…** → Computer Configuration → Policies → Windows Settings → Security Settings → **Account Policies**:

| Ustawienie | Gdzie | Wartość |
|-|-|-|
| Minimum password length | Password Policy | 12 |
| Password must meet complexity requirements | Password Policy | Enabled |
| Enforce password history | Password Policy | 10 |
| Maximum password age | Password Policy | 90 dni |
| Minimum password age | Password Policy | 1 dzień |
| Account lockout threshold | Account Lockout Policy | 5 prób |
| Account lockout duration | Account Lockout Policy | 15 minut |
| Reset account lockout counter after | Account Lockout Policy | 15 minut |

Politykę haseł domeny ustawia się tylko na poziomie domeny (Default Domain Policy lub inne GPO podpięte do korzenia domeny). Zmiana dotyczy nowych haseł.

Weryfikacja: `Get-ADDefaultDomainPasswordPolicy`, na kliencie próba zmiany hasła na zbyt krótkie (błąd).

**Granularna polityka haseł (Fine-Grained Password Policy) dla `GG_IT`:**

- **GUI:** Server Manager → Tools → **Active Directory Administrative Center** → `ad (local)` → **System → Password Settings Container** → prawy przycisk → **New → Password Settings** → nazwa `PSO_IT`, Precedence `10`, minimalna długość `14`, złożoność, blokada (5 prób, 15 min) → w **Directly Applies To** dodaj `GG_IT` → OK.
- **PowerShell:**

  ```powershell
  New-ADFineGrainedPasswordPolicy -Name "PSO_IT" -Precedence 10 -MinPasswordLength 14 -ComplexityEnabled $true `
      -PasswordHistoryCount 12 -MinPasswordAge 1.00:00:00 -MaxPasswordAge 90.00:00:00 `
      -LockoutThreshold 5 -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00 -ReversibleEncryptionEnabled $false
  Add-ADFineGrainedPasswordPolicySubject -Identity "PSO_IT" -Subjects "GG_IT"
  Get-ADUserResultantPasswordPolicy -Identity "jkowalski"
  ```

  Ostatnia komenda pokazuje, która polityka faktycznie dotyczy użytkownika (PSO ma pierwszeństwo przed domenową).

### 8.3. GPO 2: mapowanie dysków (Preferences)

GPO `U-Mapowanie-dyskow` podpięte do OU `Uzytkownicy`:

1. GPMC → `Firma` → `Uzytkownicy` → prawy przycisk → **Create a GPO in this domain, and Link it here…** → `U-Mapowanie-dyskow`.
2. Prawy przycisk na GPO → **Edit…** → **User Configuration → Preferences → Windows Settings → Drive Maps** → prawy przycisk → **New → Mapped Drive**.
3. Dysk wspólny: Action **Create**, Location `\\dc01.ad.lab.test\Dane\Wspolny`, **Reconnect**, Label `Wspolny`, Drive Letter `W:`.
4. Dysk działu (np. `I:` dla IT): Location `\\dc01.ad.lab.test\Dane\IT`, Drive Letter `I:`, potem zakładka **Common** → **Item-level targeting** → **Targeting…** → **New Item → Security Group**. Grupę wybieram przyciskiem **`…`** (okno **Select Group**: wpisuję nazwę `GG_IT` → **Check Names** → OK), a nie wpisuję jej ręcznie w polu **Group**. Po wyborze pole **SID** pod nazwą grupy ma się wypełnić (np. `S-1-5-21-…-1109`). Bez SID-u warunek nie jest rozpoznawany i dysk się nie mapuje, mimo że GPO jest zastosowane. Zaznaczam **User in group** (domyślna opcja to „Computer in group", co dla mapowania użytkownika nie zadziała). Analogicznie dla pozostałych działów.
5. Test: na kliencie `gpupdate /force`, wyloguj i zaloguj użytkownika (preferencje użytkownika stosują się przy logowaniu). W Eksploratorze widać dyski `W:` i dysk działu.

### 8.4. GPO 3: blokada Panelu sterowania dla działu Księgowość

GPO `U-Blokada-panelu-sterowania` podpięte do OU `Ksiegowosc`:

1. GPMC → `Uzytkownicy` → `Ksiegowosc` → prawy przycisk → **Create a GPO in this domain, and Link it here…**
2. **Edit…** → User Configuration → Policies → Administrative Templates → **Control Panel** → **Prohibit access to Control Panel and PC settings** → **Enabled**.
3. Test: po zalogowaniu użytkownika z `Ksiegowosc` Panel sterowania i ustawienia są zablokowane, a użytkownik z `IT` ich nie traci (polityka dotyczy tylko jednej OU).

### 8.5. Kolejność stosowania i diagnostyka

- **LSDOU:** Local → Site → Domain → OU (najbliższa OU wygrywa; ustawienia lokalne najsłabsze).
- **Dziedziczenie:** GPMC → wybierz OU → zakładka **Group Policy Inheritance** pokazuje kolejność i źródło. **Block Inheritance** (prawy przycisk na OU) blokuje wyższe polityki, **Enforced** (prawy przycisk na linku GPO) ich nie pozwala zablokować.
- **Security Filtering:** GPO → zakładka **Scope** → **Security Filtering** (domyślnie `Authenticated Users`). Gdy zawężam GPO do konkretnej grupy (usuwam `Authenticated Users`, dodaję np. `GG_IT`), usuwam przy okazji uprawnienie **Read** dla `Authenticated Users`. Konto komputera musi mieć prawo odczytu GPO, żeby pobrać politykę użytkownika, więc na zakładce **Delegation** dodaję `Authenticated Users` (lub `Domain Computers`) z uprawnieniem **Read** (bez „Apply group policy"). Bez tego GPO przestaje się stosować, mimo że użytkownik jest w grupie.
- **Wyniki:** `gpupdate /force`, `gpresult /r`, raport HTML `gpresult /h C:\gpo.html`. W GPMC: prawy przycisk na **Group Policy Results** → **Group Policy Results Wizard…** (wybór komputera i użytkownika); **Group Policy Modeling** symuluje efekt bez logowania.
- **Eksport (do dokumentacji, po sanityzacji):**

  ```powershell
  Backup-GPO -All -Path C:\GPOBackup
  Get-GPOReport -All -ReportType Html -Path C:\gpo-report.html
  ```

### 8.6. Weryfikacja

| Co | Gdzie / komenda |
|-|-|
| Polityka haseł domeny | `Get-ADDefaultDomainPasswordPolicy` |
| Polityka PSO | `Get-ADUserResultantPasswordPolicy -Identity jkowalski` |
| Zastosowane GPO na kliencie | `gpresult /r` (sekcja „Applied Group Policy Objects") |
| Mapowane dyski | Eksplorator (`W:`, dysk działu) |
| Blokada Panelu sterowania | zalogować użytkownika `Ksiegowosc` i `IT` |
| Struktura GPO | GPMC → OU → zakładki **Linked Group Policy Objects**, **Group Policy Inheritance** |

### 8.7. Snapshot

Proxmox → VM 210 i VM klienta → **Snapshots → Take Snapshot** → `po-gpo`, bez RAM.

### 8.8. Pytania do powtórki

1. W jakiej kolejności stosują się GPO i co wygrywa przy konflikcie?
2. Czym różni się Computer Configuration od User Configuration i kiedy każde się stosuje?
3. Jak sprawdzisz, dlaczego polityka się nie zastosowała?
4. Po co jest Item-level targeting i czym różni się od Security Filtering?
5. Dlaczego politykę haseł domeny ustawia się w Default Domain Policy, a dla wybranej grupy używa PSO?

Ćwiczenia break & fix do tej sekcji: BF-16, BF-17, BF-18 (sekcja 12).

---

## 9. Drukarki (rozszerzenie)

Fizyczna drukarka nie jest potrzebna. Cel: opublikowany w AD, udostępniony wydruk wdrożony przez GPO.

### 9.1. Rola serwera wydruku

**GUI:** Server Manager → **Manage → Add Roles and Features** → **Print and Document Services** → **Print Server** → Install.

```powershell
Install-WindowsFeature Print-Services -IncludeManagementTools
```

### 9.2. Wirtualna drukarka

**GUI:** Server Manager → Tools → **Print Management** → **Print Servers → DC01 → Printers** → prawy przycisk → **Add Printer…** → **Add a new printer using an existing port** → `LPT1:` lub utwórz **Local Port** → sterownik (np. **Generic / Text Only**, jeśli dostępny jest też Microsoft Print To PDF, można go użyć) → nazwa `Drukarka-Lab` → zaznacz **Share this printer** (share name `DrukarkaLab`) i **List in the directory** (publikacja w AD).

**PowerShell:**

```powershell
Add-PrinterDriver -Name "Generic / Text Only"
Add-Printer -Name "Drukarka-Lab" -DriverName "Generic / Text Only" -PortName "LPT1:" -Shared -ShareName "DrukarkaLab" -Published
```

Uprawnienia: Print Management → prawy przycisk na drukarce → **Properties → Security**: `GG_Sprzedaz` i `GG_Ksiegowosc` (Print), `GG_IT` (Manage this printer).

### 9.3. Wdrożenie przez GPO

GPO `U-Drukarki` podpięte do OU `Sprzedaz`:

1. GPMC → `Sprzedaz` → **Create a GPO in this domain, and Link it here…** → `U-Drukarki`.
2. **Edit…** → **User Configuration → Preferences → Control Panel Settings → Printers** → **New → Shared Printer** → Action **Create**, Share path `\\dc01.ad.lab.test\DrukarkaLab`, **Set this printer as the default printer** (opcjonalnie).
3. Alternatywa: Print Management → prawy przycisk na drukarce → **Deploy with Group Policy…** (wdrożenie per użytkownik lub per komputer).

### 9.4. Weryfikacja

Na kliencie: `gpupdate /force`, wylogowanie i logowanie jako użytkownik `Sprzedaz`, Settings → Bluetooth & devices → **Printers & scanners** (drukarka `Drukarka-Lab` jest na liście). Dla użytkownika z innego działu drukarki nie ma. Na DC01: Print Management → kolejka wydruku.

### 9.5. Pytania do powtórki

1. Gdzie fizycznie jest sterownik drukarki i jak trafia do klienta?
2. Czym różni się publikowanie drukarki w AD od jej udostępnienia?
3. Którą metodę wdrożenia (Preferences czy Deploy with Group Policy) wybrałbyś w większej firmie i dlaczego?

Ćwiczenie break & fix do tej sekcji: BF-19 (sekcja 12).

---

## 10. PowerShell: skrypty do repo

Każdą czynność z GUI powtarzam skryptem. Skrypty trafiają do `scripts/`, z komentarzem pomocy (`.SYNOPSIS`, `.PARAMETER`, `.EXAMPLE`), danymi fikcyjnymi i bez haseł.

| Skrypt | Co robi | Podstawa |
|-|-|-|
| `New-LabUsers.ps1` | tworzy użytkowników z CSV | sekcja 6.3 |
| `New-DeptFolders.ps1` | tworzy foldery działów i ustawia NTFS | sekcja 7.2-7.4 |
| `Get-InactiveUsers.ps1` | wypisuje konta bez logowania od N dni | niżej |
| `Reset-LabPassword.ps1` | reset hasła, odblokowanie, zmiana hasła przy logowaniu | `Set-ADAccountPassword`, `Unlock-ADAccount` |
| `Get-GroupMembersReport.ps1` | raport członków grup do CSV | `Get-ADGroupMember`, `Export-Csv` |

Przykład (`Get-InactiveUsers.ps1`):

```powershell
<#
.SYNOPSIS
Wypisuje konta użytkowników nieaktywne od N dni.
.PARAMETER Days
Liczba dni bez logowania (domyślnie 30).
.EXAMPLE
.\Get-InactiveUsers.ps1 -Days 60 | Export-Csv inactive.csv -NoTypeInformation
#>
[CmdletBinding()]
param([int]$Days = 30)
Set-StrictMode -Version Latest
Search-ADAccount -AccountInactive -TimeSpan (New-TimeSpan -Days $Days) -UsersOnly |
    Select-Object Name, SamAccountName, Enabled, LastLogonDate
```

Zasady: `[CmdletBinding(SupportsShouldProcess)]` i `-WhatIf` w skryptach, które coś zmieniają, `Set-StrictMode`, brak haseł w kodzie (`Read-Host -AsSecureString`), przykładowe wyniki w README po sanityzacji.

---

## 11. Rozszerzenia (opcjonalnie)

- **Drugi kontroler domeny (DC02):** nowa VM z Windows Server, dołączenie do domeny, `Install-ADDSDomainController -DomainName "ad.lab.test"`. Kontrola: `repadmin /replsummary`, `netdom query fsmo`. Ćwiczenie: wyłączenie DC01 i sprawdzenie logowania na DC02.
- **Kopia stanu systemu DC:** Server Manager → **Add Features → Windows Server Backup** → Tools → Windows Server Backup → Backup Once. Komenda: `wbadmin start systemstatebackup -backupTarget:<dysk lub share>`. Test odtworzenia jest częścią tygodni 5-6 roadmapy.
- **Kosz AD (Recycle Bin):** `Enable-ADOptionalFeature "Recycle Bin Feature" -Scope ForestOrConfigurationSet -Target "ad.lab.test"`. Odzyskanie: `Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects | Restore-ADObject`.
- **Windows LAPS:** zarządzanie hasłem lokalnego Administratora (`Update-LapsADSchema`, GPO „Configure password backup directory").
- **Czyszczenie DNS (scavenging)** i przegląd zdarzeń w Event Viewer.

---

## 12. Break & fix

Raz w tygodniu psuję usługę w labie, diagnozuję i zapisuję trzy linijki: objaw, przyczyna, naprawa. Przed ćwiczeniem robię snapshot, po nim naprawiam ręcznie (nie rollbackiem), a dopiero potem wpisuję wynik do dziennika.

### 12.1. Plan ćwiczeń

| ID | Sekcja | Psuję | Spodziewany objaw | Jak diagnozuję | Zrobione |
|-|-|-|-|-|-|
| BF-01 | 3 | Zatrzymuję usługę DNS Server na DC01 (`Stop-Service DNS`) | logowanie, `nslookup`, rekordy SRV nie działają | `nslookup`, `Get-Service DNS`, Event Viewer → DNS Server | |
| BF-02 | 3 | Ustawiam DNS karty DC01 na zewnętrzny resolver | brak rekordów SRV, błędy `dcdiag` | `dcdiag`, `nslookup -type=SRV _ldap._tcp.dc._msdcs.ad.lab.test` | |
| BF-03 | 4 | Zatrzymuję usługę DHCP (`Stop-Service DHCPServer`) | klient dostaje `169.254.x.x` | `ipconfig /all` na kliencie, `Get-Service DHCPServer` | |
| BF-04 | 4 | Włączam drugi serwer DHCP (OpenWRT, interfejs `Test`) | zły adres, brama lub DNS | `ipconfig /all`: pole „DHCP Server" | |
| BF-05 | 4 | Rezerwacja z błędnym MAC | klient dostaje adres z puli, nie zarezerwowany | `Get-DhcpServerv4Lease`, lista rezerwacji | |
| BF-06 | 5 | DNS klienta na `1.1.1.1` przy dołączaniu | błąd „domain controller could not be contacted" | `nslookup`, SRV, `ipconfig /all` | |
| BF-07 | 5 | Kasuję obiekt `WIN11-01` w ADUC | błąd relacji zaufania przy logowaniu | `Test-ComputerSecureChannel` | |
| BF-08 | 5 | Rozjeżdżam czas klienta względem DC | błędy Kerberos przy logowaniu | `w32tm /query /status`, `w32tm /resync` | |
| BF-09 | 6 | Przenoszę użytkownika do innej OU | zmieniają się GPO i delegacje | `gpresult /r`, DN użytkownika | |
| BF-10 | 6 | `GG_Helpdesk` resetuje hasło w OU bez delegacji | odmowa dostępu | zakładka Security OU, kreator delegacji | |
| BF-11 | 6 | Dodaję użytkownika do grupy bez ponownego logowania | brak nowego dostępu do czasu relogowania | `whoami /groups` przed i po relogowaniu | |
| BF-12 | 7 | Odbieram NTFS grupie `DL_Dane_IT` | użytkownik IT nie ma dostępu do folderu | Effective Access, `icacls`, `whoami /groups` | |
| BF-13 | 7 | Share `Read`, NTFS `Modify` (i odwrotnie) | efektywnie obowiązuje węższe uprawnienie | `Get-SmbShareAccess`, `icacls` | |
| BF-14 | 7 | Przywracam `Authenticated Users` na `F:\Dane` | wszyscy widzą wszystkie foldery | Effective Access, `icacls` | |
| BF-15 | 7 | Wypełniam dysk `F:` (`fsutil file createnew F:\big.bin <bajty>`) | zapis na udziale nie działa | `Get-Volume`, FSRM | |
| BF-16 | 8 | Linkuję GPO do złej OU albo zawężam Security Filtering | mapowanie dysków lub polityka nie działa | `gpresult /r`, GPMC → Results | |
| BF-17 | 8 | Włączam Block Inheritance na OU | polityki z wyższego poziomu nie docierają | GPMC → Group Policy Inheritance | |
| BF-18 | 8 | 5 błędnych haseł (blokada konta) | konto zablokowane | `Get-ADUser -Properties LockedOut`, `Unlock-ADAccount` | |
| BF-19 | 9 | Odbieram uprawnienie Print grupie `GG_Sprzedaz` | drukarka nie działa lub nie pojawia się | Print Management → Security, `gpresult` | |

### 12.2. Dziennik

| Data | ID | Objaw | Przyczyna | Naprawa |
|-|-|-|-|-|
| 2026-12-05 | poza planem | Ping bramy z VLAN-u labu: „host unreachable", RX 0 na `eth1.<VLAN_TAG>` w OpenWRT | Port VM OpenWRT w bridge'u miał tylko VLAN 1, bo VM była podłączona przed włączeniem VLAN-aware | Stop/start VM OpenWRT, kontrola `bridge -c vlan show` (port ma `2-4094`) |
| 2026-12-05 | poza planem | Ping routera z VLAN-u labu nie odpowiadał | Strefa `test` miała Input `reject` | Input `accept` w strefie `test` |
| 2026-12-05 | poza planem | Ping do Proxmoxa z labu: „host unreachable" | Brak forwardu `test → lan` | Zachowanie zamierzone (segmentacja), bez zmian |
| 2026-12-07 | BF-16 (wariant) | Dysk `I:` nie mapuje się użytkownikowi z `GG_IT`, mimo że GPO `U-Mapowanie-dyskow` jest zastosowane (`gpresult /r`) i uprawnienia do folderu działają | Item-level targeting: grupa `LAB\GG_IT` wpisana ręcznie, pole SID puste, więc warunek nie jest rozpoznawany | Wybór grupy przyciskiem `…` (Select Group, Check Names): SID się wypełnia. Po `gpupdate /force` i ponownym logowaniu dysk się pojawia |
| | | | | |
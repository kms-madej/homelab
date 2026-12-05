# WindowsServer + Windows11

Lab Active Directory w Proxmoxie: kontroler domeny (Windows Server 2025) i klient Windows 11.

Wartości specyficzne dla mojej sieci zapisuję jako placeholdery:

| Placeholder | Znaczenie |
|-|-|
| `<MAC_ADDRESS>` | adres MAC karty VM |
| `<VM_UUID>` | UUID z ustawień SMBIOS |
| `<BRIDGE>` | bridge w Proxmoxie |
| `<VLAN_TAG>` | tag VLAN labu |
| `<STORAGE>` | storage w Proxmoxie |
| `<ADMIN_PASSWORD>` | hasło lokalnego Administratora |
| `<DOMAIN_NAME>`, `<NETBIOS_NAME>` | nazwa domeny AD i jej krótka nazwa |
| `<DC_IP>`, `<GATEWAY_IP>`, `<SUBNET>` | adresacja labu |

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
| scsi1 | SCSI 1 | 8 GiB | IO thread, backup wyłączony | dane robocze (`D:`) |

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
| Interfejs `Test` | statyczny, `<GATEWAY_IP>`/24, bez serwera DHCP |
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

Z napędu VirtIO uruchamiam `virtio-win-gt-x64.msi` i instaluję pełny pakiet: sterowniki (w tym NetKVM dla karty sieciowej) oraz QEMU Guest Agent. Po instalacji w Proxmoxie, w zakładce Summary, widać adres IP maszyny.

### 2.5. Konfiguracja bazowa

1. Nazwa komputera: `DC01`.
2. Statyczny adres IP: `<DC_IP>`, brama `<GATEWAY_IP>`.
3. DNS: do czasu instalacji AD DS ustawiam bramę lub zewnętrzny resolver (np. `1.1.1.1`). Dopiero po awansie na kontroler domeny DNS wskazuje na sam serwer, bo wcześniej nic na nim nie odpowiada na zapytania.
4. Strefa czasowa: Warszawa.
5. Windows Update i restart.
6. Dysk 8 GiB inicjalizuję i formatuję jako `D:` (dane robocze, później udziały plikowe).

```powershell
Rename-Computer -NewName "DC01" -Restart
New-NetIPAddress -InterfaceAlias "Ethernet" -IPAddress "<DC_IP>" -PrefixLength 24 -DefaultGateway "<GATEWAY_IP>"
Set-DnsClientServerAddress -InterfaceAlias "Ethernet" -ServerAddresses "<GATEWAY_IP>","1.1.1.1"
Set-TimeZone -Id "Central European Standard Time"
Initialize-Disk -Number 1 -PartitionStyle GPT
New-Partition -DiskNumber 1 -UseMaximumSize -DriveLetter D | Format-Volume -FileSystem NTFS -NewFileSystemLabel "Dane"
```

### 2.6. Po instalacji

1. Wyjmuję oba ISO z napędów (ide0, ide2) albo ustawiam `scsi0` jako pierwszy w Boot Order.
2. Sprawdzam Guest Agenta: `Get-Service QEMU-GA`.
3. Snapshot `po-instalacji` (bez RAM), do którego wracam przed instalacją AD DS.

### 2.7. Weryfikacja

```powershell
hostname                       # DC01
ipconfig /all                  # statyczny IP, brama, DNS
Test-NetConnection 1.1.1.1     # internet z labu
Get-Volume                     # C: i D:
```

---

## 3. Dalsze kroki

- Rola AD DS i awans do kontrolera domeny (`<DOMAIN_NAME>`, `<NETBIOS_NAME>`)
- DNS (forwardery, strefa odwrotna) i DHCP
- OU, użytkownicy, grupy (AGDLP)
- VM `WIN11-01` (Win11 Pro, TPM 2.0, VirtIO) i dołączenie do domeny
- GPO: polityka haseł, mapowanie dysku, trzecia polityka
- Udział plikowy z NTFS
- Drukarki

## 4. Break & fix

| Data | Objaw | Przyczyna | Naprawa |
|-|-|-|-|
| 2026-12-05 | Ping bramy z VLAN-u labu: „host unreachable", RX 0 na `eth1.<VLAN_TAG>` w OpenWRT | Port VM OpenWRT w bridge'u miał tylko VLAN 1, bo VM była podłączona przed włączeniem VLAN-aware | Stop/start VM OpenWRT, kontrola `bridge -c vlan show` (port ma `2-4094`) |
| 2026-12-05 | Ping routera z VLAN-u labu nie odpowiadał | Strefa `test` miała Input `reject` | Input `accept` w strefie `test` |
| 2026-12-05 | Ping do Proxmoxa z labu: „host unreachable" | Brak forwardu `test → lan` | Zachowanie zamierzone (segmentacja), bez zmian |
| | | | |
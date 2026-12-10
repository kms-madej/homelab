# Dokumentacja: lab Windows Server i Active Directory

Opisy architektury i decyzji dla labu AD na Proxmoxie. Kroki odtworzenia są w runbooku [`runbooks/windows-server-lab.md`](../runbooks/build-lab.md), a skrypty w [`scripts/`](../scripts/).

Adresy w dokumentach pochodzą z zakresu dokumentacyjnego `192.0.2.0/24` (RFC 5737), domena to `ad.lab.test` (NetBIOS `LAB`).

| Dokument | Zawartość |
|-|-|
| [`lab-architecture.md`](lab-architecture.md) | maszyny, sieć, decyzje i kompromisy |
| [`ad-dns.md`](ad-dns.md) | kontroler domeny, DNS, strefa odwrotna |
| [`dhcp.md`](dhcp.md) | zakres, opcje, rezerwacja, autoryzacja |
| [`ou-and-groups.md`](ou-and-groups.md) | OU, model AGDLP, delegacja |
| [`file-share-permissions.md`](file-share-permissions.md) | udział SMB i uprawnienia NTFS |
| [`gpo.md`](gpo.md) | polityki grup i diagnostyka |
| [`printing.md`](printing.md) | serwer wydruku i wdrożenie drukarki |
| [`break-and-fix-log.md`](break-and-fix-log.md) | plan i dziennik ćwiczeń awaryjnych |
| [`anki-lab-ad.tsv`](anki-lab-ad.tsv) | fiszki do importu w Anki (50 pytań) |

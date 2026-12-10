# Polityki grup (GPO)

## Zestaw polityk

| GPO / ustawienie | Poziom | Efekt |
|-|-|-|
| Default Domain Policy (Account Policies) | domena | min. 12 znaków, złożoność, historia 10, maks. wiek 90 dni, blokada po 5 próbach na 15 minut |
| `PSO_IT` (Fine-Grained Password Policy) | grupa `GG_IT` | min. 14 znaków, historia 12; ma pierwszeństwo przed polityką domeny |
| `U-Mapowanie-dyskow` | OU `Uzytkownicy` | dysk `W:` dla wszystkich, dysk działu (np. `I:`) warunkowany grupą |
| `U-Blokada-panelu-sterowania` | OU `Ksiegowosc` | blokada Panelu sterowania i Ustawień |

Konwencja nazw: `U-…` dla ustawień użytkownika, `C-…` dla ustawień komputera. Domyślnych polityk używam wyłącznie do polityki haseł.

## Kolejność stosowania

LSDOU: Local → Site → Domain → OU. Najbliższa OU wygrywa, ustawienia lokalne są najsłabsze. Wyjątki: **Block Inheritance** (blokuje wyższe polityki) i **Enforced** (wymusza politykę mimo blokady). Przy tym samym poziomie decyduje Link Order.

## Ważne szczegóły

- **Item-level targeting:** grupę wybieram przyciskiem `…` (Select Group, Check Names), żeby pole SID się wypełniło. Wpisana ręcznie nazwa nie jest rozpoznawana i dysk się nie mapuje, mimo że GPO jest zastosowane. Wybieram opcję „User in group".
- **Security Filtering:** po zawężeniu do grupy dodaję `Authenticated Users` (lub `Domain Computers`) z samym prawem **Read** na zakładce Delegation. Od MS16-072 GPO użytkownika pobiera się w kontekście komputera.
- **`NoControlPanel`** blokuje i Panel sterowania, i Ustawienia. Jeśli użytkownik ma zachować np. drukarki, używam „Show only specified Control Panel items" (np. `Microsoft.DevicesAndPrinters`).
- **Polityka haseł domeny** działa tylko z poziomu domeny. Wyjątki robię przez PSO.

## Diagnostyka

```powershell
gpupdate /force
gpresult /r
gpresult /h C:\gpo.html
Get-ADUserResultantPasswordPolicy -Identity <użytkownik>
```

GPMC: **Group Policy Results** (co faktycznie się zastosowało), **Group Policy Modeling** (symulacja), zakładka **Group Policy Inheritance** (kolejność i blokady). Zdarzenia: Event Viewer → Applications and Services Logs → Microsoft → Windows → GroupPolicy → Operational.

## Break & fix

- BF-16: GPO podpięte do złej OU lub zawężone filtrem (w dzienniku także wariant z ILT bez SID).
- BF-17: Block Inheritance na OU.
- BF-18: blokada konta po błędnych hasłach.

## Jak odtworzyć

Runbook, sekcja 8. Skrypt `New-LabPasswordPolicy.ps1` obejmuje politykę haseł i PSO; polityki Preferences ustawiam ręcznie w GPMC jako część nauki.

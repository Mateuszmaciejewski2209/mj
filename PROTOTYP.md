# MJ – prototyp (survivors-like w domu)

Pętla gry: **60 s na zbieranie i barykady → fala wrogów → przerwa ze sklepikarzem → kolejna fala**.

## Sterowanie
- **WASD / strzałki**: ruch
- **E**: akcja (przytrzymaj przy oknie/drzwiach = deska, przy szafce = przeszukaj; schody, sklep)
- **Q**: apteczka
- **Enter**: pomiń odliczanie (start fali)
- **Esc**: pauza
- **F11**: pełny ekran
- Strzelanie jest automatyczne: celuje w najbliższego widocznego wroga, a okna nie blokują pocisków.

## Struktura
| Folder | Co tam jest |
|---|---|
| `game/` | `main.tscn` + `game.gd`: fazy, zasoby, spawn fal |
| `house/` | `house_layout.gd`: **mapa domu w ASCII, edytuj tutaj**; `house.gd`: kolizje, A*, barykady |
| `player/` | gracz: ruch, auto-strzał, interakcje |
| `enemies/` | wrogowie: typy, szukanie drogi, oblężenie wejść, schody |
| `loot/` | tabele łupów, bonusy, oferta sklepu |
| `ui/` | HUD, minimapa, okno sklepu |
| `npc/`, `combat/`, `fx/` | sklepikarz, pociski, efekty |

Grafika to placeholdery rysowane kodem (`_draw`) w skali pixel art 32 px na kafel, z ciemnymi obrysami w klimacie Necesse (rozdzielczość bazowa 960×540, okno 1600×900). Wspólny rysunek postaci ludzkich: `player/humanoid_art.gd`.
Później podmieniamy je na sprite'y i TileMapLayer.

## Coop (GD-Sync, do 4 graczy)
- Start gry pokazuje menu: **Graj sam**, **Hostuj / Dołącz w LAN** (bez kont i kluczy), **Hostuj / Dołącz online**.
- Online wymaga kluczy API z gd-sync.com (konto, potem klucz w panelu). Obaj gracze muszą mieć **te same** klucze.
  - Ustawienie: dwuklik `tools/ustaw-klucze-gdsync.bat`, wklej Public i Private Key. Skrypt zapisze je
    w zmiennych środowiskowych `GDSYNC_PUBLIC_KEY` / `GDSYNC_PRIVATE_KEY`. Potem zamknij całkowicie Steam i Godota.
  - Nie wpisuj kluczy w Projekt → Narzędzia → GD-Sync: to tworzy `addons/GD-Sync/keys.cfg`, który ma pierwszeństwo
    (plik jest w `.gitignore`, ale lepiej trzymać klucze w jednym miejscu).
  - Kluczy nie wrzucamy do repo ani na czat – przekazujcie je np. przez menedżer haseł.
  - Przy eksporcie gry plugin sam wbuduje klucze ze zmiennych środowiskowych komputera, który eksportuje.
  - Bez kluczy przyciski online w menu są nieaktywne.
- Obaj gracze wpisują tę samą nazwę lobby. Host klika **Start gry**.
- Zasady: host liczy wrogów, fale, barykady i szafki. Każdy ma własny ekwipunek i zbiera swoje łupy.
  Kto zginie, wraca w przerwie z połową HP. Gra kończy się, gdy padną wszyscy.
- Esc w coopie nie zatrzymuje gry. M wychodzi do menu, R (host) restartuje po przegranej.
- Szybki test na jednym komputerze: Debug → Customize Run Instances → 2 instancje,
  argumenty `--host --autostart=2` i `--join`. Inne argumenty: `--solo`, `--lobby=nazwa`, `--online`.
- Kod sieci: `game/net.gd`, menu: `ui/menu.gd`.

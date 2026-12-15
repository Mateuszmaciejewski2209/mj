# MJ – prototyp (survivors-like w domu)

Pętla gry: **60 s na zbieranie i barykady → fala wrogów → 2 min przerwy ze sklepikarzem → kolejna fala** (Enter skraca odliczanie).

## Sterowanie
- **WASD / strzałki**: ruch
- **Mysz**: celowanie (latarka świeci tam, gdzie celujesz)
- **LPM / Spacja**: atak bronią w ręku (przytrzymaj = seria)
- **1–3 / kółko myszy**: zmiana broni
- **E**: akcja (przytrzymaj przy oknie/drzwiach = deska, przy szafce = przeszukaj; schody, sklep)
- **Q**: apteczka
- **Enter**: pomiń odliczanie (start fali)
- **Esc**: pauza
- **F11**: pełny ekran

## Struktura
| Folder | Co tam jest |
|---|---|
| `game/` | `main.tscn` + `game.gd`: fazy, zasoby, spawn fal; `profile.gd`: postać gracza; `stats.gd`: statystyki gier |
| `house/` | `house_layout.gd`: **mapy lokacji w ASCII (dom w 3 rozmiarach, stodoła w 2), edytuj tutaj**; `house.gd`: kolizje, A*, barykady, podwórko i farma; `stairs_marker.gd`: oznaczenie schodów |
| `player/` | gracz: ruch, celowanie i ręczny atak bronią w ręku, interakcje; `humanoid_art.gd`: rysunek postaci (ubrania, fryzury, broń w dłoni) |
| `enemies/` | `enemy_types.gd`: **statystyki wszystkich wrogów i bossów, balans tutaj**; `enemy.gd`: szukanie drogi, oblężenie, schody; `boss.gd`: umiejętności bossów |
| `loot/` | tabele łupów, bonusy, oferta sklepu |
| `ui/` | HUD, minimapa, okno sklepu; `menu.gd` + `menu_backdrop.gd` + `character_preview.gd`: menu, kreator postaci, statystyki |
| `npc/`, `combat/`, `fx/` | sklepikarz, pociski, efekty; `combat/weapons.gd`: **bronie i ich balans**; `fx/night.gd`: **dzień, noc i latarka** |

Grafika to placeholdery rysowane kodem (`_draw`) w skali pixel art 32 px na kafel, z ciemnymi obrysami w klimacie Necesse (rozdzielczość bazowa 960×540, okno 1600×900). Wspólny rysunek postaci ludzkich: `player/humanoid_art.gd`.
Później podmieniamy je na sprite'y i TileMapLayer.

## Dzień i noc
- Przygotowanie i przerwa to dzień: widać cały dom, zbierasz i barykadujesz.
- 12 s przed końcem dnia zapada zmrok (alarm „Zapada zmrok”); fala to noc, po fali przez 3 s świta.
- W nocy widać tylko stożek latarki w stronę kursora (45°, 8 kafli) i krąg ok. 1,5 kafla wokół gracza.
  Ściany i zamknięte drzwi zatrzymują światło, okna i przejścia nie.
- Z ciemności widać tylko świecące oczy wrogów; minimapa w nocy nie pokazuje wrogów, tylko stan wejść.
- W coopie widać latarki wszystkich graczy (ich kierunek i ulepszenia idą przez sieć).
- Ulepszenia (w każdej wizycie u sklepikarza jest co najmniej jedno): Szerszy reflektor +15° (maks. 150°),
  Mocniejsza żarówka +20% zasięgu (maks. 560 px), Lampka czołowa +50% kręgu (maks. 140 px).
  W szafkach może trafić się Bateria (+15% zasięgu, +10°).
- Strojenie: stałe na górze `fx/night.gd` (czasy zmierzchu, krycie nocy, jasność) i limity w `loot/loot.gd`.

## Lokacje i rozmiar mapy
Miejsce wybierasz po kliknięciu „Graj sam” (ekran nowej gry) albo w lobby po jego utworzeniu (wybiera host, reszta widzi jego wybór).
Karty pokazują rozmiar mapy dla bieżącej liczby graczy. Tu w przyszłości dojdzie wybór klasy postaci.
Rozmiar mapy zależy od liczby graczy: mniej graczy to mniejsza mapa i mniej wejść do pilnowania.
| Lokacja | 1 gracz | 2 graczy | 3–4 graczy |
|---|---|---|---|
| Dom na przedmieściach | mały 24×17, 8 wejść | średni 32×21, 12 wejść | duży 40×26, 16 wejść |
| Stodoła na farmie | mała 26×16, 8 wejść | mała | duża 34×20, 14 wejść |
- Stodoła: boksy z belami siana, 4 drabiny na strych, wielkie wrota po bokach; wokół pola (pszenica, kapusta, dynie, kukurydza), stogi i traktor.
- Schody i drabiny mają pulsującą ramkę i strzałkę z nazwą piętra docelowego (widać je też w nocy).
  Gdy są poza ekranem, przy krawędzi pokazuje się strzałka do najbliższych.
- Test konkretnej mapy: argument `--dom=maly|sredni|duzy|stodola_mala|stodola_duza`.

## Bronie
Każdy zaczyna z **pistoletem**; inne bronie i ich ulepszenia kupuje się u sklepikarza. Do 3 broni naraz,
w ręku jedna (1–3 albo kółko myszy, nowo kupiona od razu trafia do ręki). Atak jest **ręczny**: celujesz myszą
(tam świeci latarka), atakujesz LPM albo spacją, przytrzymanie = seria w tempie broni. Naboje są ograniczone,
więc to gracz decyduje, kiedy i w co strzelać. Celownik w miejscu kursora pokazuje przeładowanie, a gdy brakuje naboi, robi się czerwony.

| Broń | Typ | Na start | Ulepszenia (poz. 2 → 5) |
|---|---|---|---|
| Pistolet | palna | szybki, średni zasięg | szybszy spust → przebicie 1 → druga kula → szybszy spust i cięższe kule |
| Strzelba | palna | 6 śrutów w wachlarzu z bliska | +1 śrut → +20% zasięgu → +2 śruty i węższy wachlarz → śrut przebija 1 |
| Karabin | palna | daleko, przebija 2 | szybsze przeładowanie → przebicie +1 → cięższa kula → przebicie +1 i szybciej |
| Miecz | biała | szybkie cięcie łukiem 120° | łuk 145° → dłuższe ostrze → szybsze cięcia → łuk 180° i dłuższe ostrze |
| Topór | biała | ciężki zamach łukiem 160°, mocny odrzut | 210° → 260° i dłuższy trzonek → 310° i mocniejszy odrzut → pełny obrót 360° |
- Każdy poziom broni daje też obrażenia +15%.
- U sklepikarza (5 ofert) są do dwóch ofert broni: ulepszenie broni w ręku (albo innej posiadanej) i nowa broń,
  jeśli masz wolne miejsce. Do tego zawsze ulepszenie latarki i podstawowy zapas, reszta losowa.
- Ulepszenia ogólne ze sklepu (obrażenia, szybkość, zasięg, przebicie, dodatkowy pocisk) działają na wszystkie bronie.
- Broń palna zużywa naboje; biała nie zużywa nic i tnie też w ciemności.
- Pociski sprawdzają trafienie na całej drodze od gracza, więc trafiają też wroga stojącego tuż przy graczu.
- Balans: `combat/weapons.gd` (DATA, LEVELS i `stats()`).

## Postać i statystyki
- Menu → **Postać**: nick, kolor skóry, fryzura i jej kolor, góra (koszulka, bluza, kurtka, kamizelka, płaszcz),
  dół (spodnie, dresy, szorty, spódnica), kolory ubrań i butów. Zapis: `user://profil.cfg`.
- W coopie każdy widzi wygląd i nick innych graczy oraz ich cięcia.
- Menu → **Statystyki**: gry, fale, zabójstwa (też każdą bronią), bossowie, czas, rekordy i 10 ostatnich gier.
  Zapis po każdej grze (koniec, wyjście do menu); próby krótsze niż 20 s bez fali się nie liczą. Plik: `user://statystyki.cfg`.
- `user://` na Windows to `%APPDATA%\Godot\app_userdata\MJ`.

## Wrogowie
| Klasa | Kto | Od fali | Cecha |
|---|---|---|---|
| light | Lekki | 2 | szybki, słaby, mało psuje barykady |
| medium | Średni | 1 | podstawowy |
| heavy | Ciężki | 3 | wolny taran: dużo HP, szybko łamie barykady |
| boss | Niszczyciel | 5, 15, 25… | 600 HP, łamie barykady w sekundy, po zamachu szarżuje na gracza w zasięgu wzroku |
| boss | Matka roju | 10, 20, 30… | 450 HP, co 5 s wypuszcza 2 lekkich (maks. 30) |

- Boss przychodzi co 5 fal (`EnemyTypes.BOSS_EVERY`), a w jego fali jest o 40% mniej zwykłych wrogów.
- HP bossa rośnie o 50% przy każdym kolejnym pojawieniu się i o 50% za każdego dodatkowego gracza.
- Na górze ekranu jest pasek HP bossa; czerwony pierścień pod nim to zapowiedź umiejętności.
- Łupy po bossie: 20–30 złomu dla zabójcy oraz bonus, apteczka, 3 deski i 24 naboje na ziemi.
- Nowy boss: wpis w `BOSSES` i `BOSS_ORDER`, umiejętność w `Boss._ability`, nazwa na końcu `IDS` (kolejność `IDS` idzie przez sieć, nie zmieniamy jej).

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

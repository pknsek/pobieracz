# Pobieracz

Mega lekka aplikacja na Maca do pobierania filmów i muzyki (YouTube, Instagram, TikTok i [tysiące innych stron](https://github.com/yt-dlp/yt-dlp/blob/master/supportedsites.md)) jako **MP3** lub **MP4**.

## ⬇️ [Pobierz Pobieracz.dmg](https://github.com/pknsek/pobieracz/releases/latest/download/Pobieracz.dmg)

Nic więcej nie trzeba instalować — wszystko jest w środku.

1. Otwórz pobrany plik i przeciągnij **Pobieracz** do **Aplikacji**.
2. Za pierwszym razem macOS ją zablokuje (aplikacja nie ma płatnego podpisu Apple):
   - **macOS 15 i nowsze:** kliknij **Gotowe** → **Ustawienia systemowe → Prywatność i ochrona** → na dole **Otwórz mimo to**.
   - **macOS 13–14:** prawy przycisk na aplikacji → **Otwórz** → **Otwórz**.
3. Skopiuj link, otwórz Pobieracz (link wklei się sam), wybierz MP3 / MP4 i kliknij **Pobierz**. Plik ląduje w **Pobranych** (inny folder: przycisk z ikoną folderu).
4. O nowej wersji aplikacji Pobieracz powie sam — wystarczy kliknąć **Pobierz aktualizację**.

Wymagania: macOS 13 Ventura lub nowszy, procesor Apple (M1 i nowsze). Maki z procesorem Intel nie są obsługiwane.

## Co jest w środku

Nakładka na [yt-dlp](https://github.com/yt-dlp/yt-dlp) (Unlicense). W paczce są też [FFmpeg](https://ffmpeg.org) — statyczne buildy z [ffmpeg.martin-riedl.de](https://ffmpeg.martin-riedl.de) (GPL, kod źródłowy na [ffmpeg.org](https://ffmpeg.org/download.html)) — oraz [Deno](https://deno.com) (MIT). yt-dlp aktualizuje się automatycznie raz dziennie.

Aplikację buduje GitHub Actions (`build.sh`) przy każdej zmianie w `main`.

Używaj zgodnie z prawem i regulaminami serwisów — pobieraj treści, do których masz prawo.

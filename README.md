# Pulse – a light iOS music player

Pulse is a SwiftUI music player for your own audio files (mp3, m4a, aac, wav, aiff, flac, caf), made to look and feel like Apple Music on iOS 26.
It needs no Mac to build: GitHub Actions makes the app, and you sideload it with AltStore or Sideloadly.

**New in 3.0:** a Browse hub with albums, artists and genres; real playlists with smart lists and M3U import/export; bookmarks, an A–B loop and richer sleep timers; custom cover art; a listening heatmap, Year in Review and weekly goals; Spotlight search; CSV and playlist backups; seven accent colors and a theme switch. All 143 additions are listed in [FEATURES.md](FEATURES.md).

## Features

- **Library:** one Songs screen with a large title, a pull-down search bar, sort (title, artist, recently added), a favorites filter and Play / Shuffle buttons. Playback follows the list you're looking at
- **Adding music:** **+** opens Files, and "Open with Pulse" works from AirDrop or Files. Songs are copied in at their original quality, untouched
- **Private storage:** songs live in a folder inside the app (Library/Application Support/Music) that the Files app doesn't show. Songs from older versions are moved there by themselves
- **Mini player:** a floating Liquid Glass pill like Apple Music's. Swipe left/right to skip, up to open the player
- **Full player:**
  - full screen (color reaches under the notch), drag down to close
  - big cover that shrinks when paused
  - background color taken from the cover (or plain gray in Settings)
  - scrub bar, volume bar, and Apple Music's bottom row: Lyrics, AirPlay with the speaker's name, Queue
  - embedded lyrics (ID3 / iTunes tags)
  - ⋯ menu with Share, Sleep Timer and Delete
- **Up Next queue:** inside the player, with shuffle and repeat on top. Swipe a song right for Play Next, or use Add to Queue. Drag the ≡ handles to reorder anything coming up.
- **Playing bars** on the current song's cover: 5 bars from bass (left) to treble (right), from a live FFT of the song
- **Gapless playback and crossfade (0–12 s):** the next song is loaded ahead and starts on the exact end of the current one, or blends in
- **Equalizer** (in Settings): ten bands with Apple's `AVAudioUnitEQ`, live while playing, and presets like Bass Boost, Vocal, Rock and Podcast — plus a custom curve you drag yourself
- **Song Stats** in every song's ⋯ menu: plays, time, rank, first and last played, tags, file details and a cover-art shortcut
- **Sleep timer:** 5 to 90 min presets, a custom 5–180 min timer, or end of song, with a soft fade-out
- **Player Tools** (⋯ menu): jump 10/30 s, A–B loop, bookmarks, queue time and shuffle, similar songs, share, keep screen awake
- **Settings** (gear): Always Shuffle, Haptics, Player Color, Theme, Accent Color, Keep Screen Awake, Browse, Playlists, Insights, Tools, stats export / import
- **Listening stats** (in Settings):
  - lifetime listening time
  - a chart of the last 7 days
  - top artists and top songs
  - plays, day streak and most in one day
- **Lock screen and Control Center** controls with cover art
- **Instant launch:** the song list and small covers are saved, so the app opens with everything already there
- Remembers the last song and where you were in it

## How it's built

- `Sources/Player.swift` handles playback and data:
  - `AVAudioPlayer` playback
  - queue, shuffle, repeat and the sleep timer
  - lock screen info
  - listening stats
  - the library and cover-art caches
- `Sources/App.swift` has the main screens in SwiftUI: the list, mini player, full player, queue and stats
- `Sources/Extras.swift` holds the tag index, playlists, bookmarks, A–B loop, themes and helpers
- `Sources/BrowseViews.swift` is Browse, Albums, Artists, Genres, Favorites, History and search
- `Sources/PlaylistViews.swift` is playlists, smart lists, the add-songs sheet and M3U export
- `Sources/InsightsViews.swift` is the heatmap, Year in Review, hourly chart, goals and top lists
- `Sources/ToolsViews.swift` is player tools, custom covers, duplicates, bookmarks and backup/export
- `Sources/System.swift` is Spotlight indexing, CSV/M3U files and custom cover storage
- `FEATURES.md` lists every feature added in 3.0
- `project.yml` is the XcodeGen project file (iOS 26.1+, iPhone, portrait)
- `.github/workflows/build.yml` is the GitHub Actions build that makes the unsigned IPA
- Battery and speed:
  - `@Observable` state means views only redraw when their own data changes
  - covers are shrunk with ImageIO and cached in memory and on disk
  - the progress bar and playing bars only update while music plays

## Build without a Mac

Push to GitHub, and the **Build IPA** action builds an unsigned IPA.
Download **MusicPlayer-ipa** from the run's **Artifacts** section, unzip it, then sideload the `.ipa` with AltStore or Sideloadly. They sign it with your Apple ID.

## Build on a Mac

```sh
brew install xcodegen
xcodegen generate
open MusicPlayer.xcodeproj
```

Pick your team under Signing & Capabilities, then run it on your iPhone.

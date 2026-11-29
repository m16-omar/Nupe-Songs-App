# Nupe Songs: UX/UI Review & Improvement Plan

**Scope:** Flutter app, iOS and Android, reviewed from the code in `lib/views` and `lib/controllers`.
**Goal:** Daily listening retention.
**Users:** Nupe diaspora, local Nigerian listeners (often on mid- or low-end Android with costly data), artists/uploaders, and older listeners.
**Rule:** Keep the concept, which means the dark midnight base, the blue/green/red tricolor, ambient glow orbs, the floating glass nav and mini player, and rounded cards. Everything below improves that design; none of it replaces it.

---

## 0. What's already good (keep it)

| Area | Why it works |
|---|---|
| Tricolor brand system plus dark midnight base with ambient orbs | Distinctive and culturally rooted, so it doesn't look like a generic Spotify clone. Keep it. |
| Floating mini player with a thin progress line | Right pattern, right position, good information density. |
| Synced lyrics with auto-scroll and a top/bottom fade mask | A standout feature for heritage music. Promote it more (see §4). |
| Search: filter chips plus "See All" jumping to a chip, and the "No results" empty state | Clean, familiar pattern. |
| Album/Artist sheets with **Play All** in a `DraggableScrollableSheet` | Good quick-access pattern. |
| `IndexedStack` for tabs | Keeps scroll position and state per tab. |
| Pull-to-refresh on tabs | Expected and present. |
| Confirm dialogs for Delete/Clear playlist | Correct for destructive actions. |
| Onboarding: 3 slides, Skip, a colour per slide | Short, skippable, on-brand. |
| Auth: inline validation, password eye toggle, spinner inside the button, guest option | All solid basics. |

---

## 1. Trust & retention blockers (fix these first)

The visual design is not what threatens retention most. Several features look finished but are fake or broken. A user who downloads a song, goes offline, and finds it won't play, or who sees a "Django Backend Connected" notification, stops trusting the app.

| # | Issue | Where | Impact |
|---|---|---|---|
| 1.1 | **Downloads are not real.** The app waits 1s, saves only the song ID, and adds a hard-coded **257,698,037 bytes (~245 MB) per song** to storage used. Nothing plays offline. Guest "Offline Mode" depends on this. | `song_tile.dart:271-290`, `music_controller.dart:804` | **High** |
| 1.2 | **The "Equalizer" changes playback speed and balance, not EQ.** "Rock" plays songs at **1.03× speed** and shifted right, which alters the music. That's especially bad for traditional recordings. | `player_controller.dart:273` | **High** |
| 1.3 | **Sleep timer calls `exit(0)`.** Apple rejects apps that quit themselves, and on Android it looks like a crash. | `main.dart:71-77` | **High (iOS review)** |
| 1.4 | **Playlists can't be opened.** The playlist tile has no `onTap`, so users create playlists and add songs but can never see or play them. | `home_screen.dart:2853` | **High** |
| 1.5 | **The search bar on Home does nothing.** It's an unconnected `TextField`. | `home_screen.dart:874` | **High** |
| 1.6 | **Placeholder content shown as real:** hard-coded notifications ("Django Backend Connected… 5 songs"), an always-on red dot on the avatar, `Go Premium` → `onTap: () {}`, the "Recently Added ▾" sort that does nothing, Library "See all" → a fake snackbar, and the same `avatar.png` for every user. | `home_screen.dart:825, 2193, 2690, 3153, 3547, 3666` | **High** |
| 1.7 | **"Add to Playlist" sheet layout bug:** an `Expanded` inside a `mainAxisSize.min` Column in a bottom sheet throws a layout error once playlists exist. The empty state says "Create one first!" with no button. | `song_tile.dart:356-389` | **High** |
| 1.8 | **Recently Played lives only in memory.** It's lost on every app restart, so the most important retention row is wrong on every cold start. | `player_controller.dart:105` | **High** |
| 1.9 | **"Download over Wi-Fi only" is saved but never enforced.** | `settings_controller.dart:119` | Medium |

---

## 2. UX improvements (flows & navigation)

### 2.1 Guest flow: replace the dead end · **High**
**Before:** A guest with no downloads sees "Access Restricted / Offline Mode Only… online catalog browsing is restricted." There is nothing to do except sign up.
**After:** Let guests **browse and stream**, and gate only actions that need an account (download, favourite, playlist). When a guest taps one, show a bottom sheet: *"Save this song for later. Create a free account to download and build playlists."* with **Continue with email** and **Not now**.
Why: a new user who hears a song in the first 30 seconds is much more likely to return. A wall at first launch loses them.

### 2.2 Make tap-to-play consistent · **High**
**Before:** Tapping a song **opens the full player** in Search, Library and Made For You, but **only starts playback** in Home › Popular and Recently Played.
**After:** Tapping a row **always plays and shows the mini player** without navigating away. Only the mini player (or a dedicated "Now playing" action) opens the full player. Users can then queue up browsing without being thrown into the player each time.

### 2.3 Fix "See all" destinations · **Medium**
| Section | Today | Should go to |
|---|---|---|
| Home › Recently Played | Library › Playlists | A full "Recently Played" list |
| Home › Made For You | Library › Playlists | A full "New Releases" list |
| Home › Popular This Week | Library › Songs | OK, or a dedicated "Popular" list |
| Library › Recently Played | Fake snackbar | The same "Recently Played" list |

### 2.4 Simplify the Library information architecture · **Medium**
**Before:** 6 sub-tabs (Playlists, Songs, Albums, Artists, Downloads, Favorites), and Favorites appears **twice**: as a sub-tab and as a special "Favorites" playlist. Home's category row repeats the same 5 shortcuts.
**After:**
- Library = **Playlists · Liked · Downloads · Artists · Albums**. Drop "Songs", since that's the whole catalogue and belongs in Search/Browse, not "my library".
- Use one Favorites concept, called **Liked Songs**, pinned as the first playlist row with the heart cover.
- Home category row: keep the visual style but make it **discovery** shortcuts (e.g. *Traditional · Contemporary · Wedding · Ramadan/Sallah · New*), since Library already covers personal content.

### 2.5 Onboarding → first song in under 60s · **Medium**
- Rewrite slide copy to promise only real features. Slide 2 promises "local offline audio tracks" and slide 3 "equalizer modes".
- Suggested: **1.** *Nupe music, old and new* · **2.** *Listen offline, save your data* · **3.** *Sing along with synced lyrics*.
- After onboarding, consider one optional screen: *"Pick 3 artists you love"*. It powers Home immediately and gives you follow data (see §4).

### 2.6 Splash → content faster · **Medium**
**Before:** About 1.9s of artificial delay with fake status text ("Scanning Nupe music archive…"), then a 900ms fade, so **~3s to content**.
**After:** Wait only for `tryAutoLogin()` plus a minimum ~600ms for the logo animation, then fade in 300ms. Show Home with skeleton loaders while the catalogue loads. Remove the fake status lines.

### 2.7 Player screen flows · **Medium**
- Add **swipe-down to dismiss**. The chevron is there, but users expect the gesture.
- Add a **Queue / Up next** button so users can see what plays next.
- Add **Share**, which for Nigeria means WhatsApp first (see §4).
- Move **Volume** out of the app bar. Hardware buttons cover it, so the slot can hold Share or Queue instead.

### 2.8 Settings · **Low–Medium**
- Rename the tab from **Settings → "You"** or **"Profile"**, since it holds the account, downloads and more. The Home avatar already points there.
- **Confirm before "Clear Downloaded Cache"**, which is destructive and currently instant.
- Hide **"SD Card"** on iOS, where it doesn't apply.
- Replace the "Profile Photo" dialog with a real profile edit (name, photo) or remove it.

---

## 3. UI polish

### 3.1 Typography scale · **High**
The code uses **16 different font sizes** (9, 10, 10.5, 11, 11.5, 12, 12.5, 13, 14, 15, 16, 18, 20, 26, 28, 34). Collapse them into a token scale defined once in `ThemeData.textTheme`:

| Token | Size / weight | Use |
|---|---|---|
| `display` | 28 / w800 | Screen titles (Home greeting, Library, Search) |
| `title` | 20 / w700 | Sheet and dialog titles, player song title (keep 24–26 there) |
| `section` | 18 / w700 | Section headers ("Recently Played") |
| `body` | 15 / w600 | Row titles (song, album, artist) |
| `bodySecondary` | 13 / w400 | Row subtitles (artist, "12 songs") |
| `label` | 12 / w600 | Chips, nav labels, badges, **the minimum anywhere** |

**Raise to ≥12:** nav labels (10), category tile labels (10), Made For You artist line (10.5), Library recently-played titles (10), `PREMIUM` badge (9), notification time (10), auth field labels (11).

Older users are a stated audience, so test everything at **system text size 1.3×**. Fixed heights will clip: `SizedBox(height: 160/165/90)`, the 74×74 category tiles, and 64px lyric rows. Use `minHeight` constraints or derive heights from `MediaQuery.textScalerOf`.

### 3.2 Contrast (dark mode) · **High**
| Element | Today | Approx ratio | Fix |
|---|---|---|---|
| Subtitles | white @ 38–45% | ~3.4–4.5:1 | white @ **65%** (≈ `#A6A6AD`) |
| Song index, search hint, `white30` | white @ 30% | ~2.5:1 | white @ 50% minimum for non-essential text |
| Slider/progress active track | `#001199` on `#03040B` | **~1.3:1, nearly invisible** | Use a **dark-mode brand-blue tint** e.g. `#4D63FF` for tracks and progress. Keep `#001199` for fills behind white text. |
| Mini-player play button | `#001199` circle on dark | Edge disappears | Same blue tint, or the tricolor gradient used on the big play button |

The brand stays the same. This adds a lighter blue for dark surfaces, which every brand with a deep primary needs.

### 3.3 Spacing & alignment · **Medium**
- Define a spacing scale: **4 · 8 · 12 · 16 · 20 · 24 · 32**. The code already mostly does this; just make it consistent.
- Horizontal page gutter = **20** everywhere. Library's album/artist tiles sit inside an extra 20 padding, so they're misaligned with Home and Search rows.
- **Safe-area bug:** the nav bar is a fixed 84px with 14px bottom padding, and the mini player is pinned at `bottom: 92`. On iPhones with a home indicator (34px) and Android gesture nav, labels crowd the indicator. Use `MediaQuery.paddingOf(context).bottom` for both, and compute the 180px end-of-list spacer from those values instead of hard-coding it.
- Section rhythm: 28 between sections and 14 header→content is good. Keep it.

### 3.4 Visual consistency · **Medium**
- The Favorites playlist cover uses **purple `#7A1CA8`**, which is off-brand. Use the **brand red** heart, since favourites are red everywhere else.
- Corner radius: you use 12, 14, 16, 20, 24, 28 and 32. Standardise on **12 (thumbs), 16 (buttons and inputs), 24 (cards and sheets), and 32 (player art)**.
- Sheets: some have a grab handle and some don't. Add it to all of them.
- `SongTile` has a **play circle that does the same as tapping the row**, which is redundant. Replace it with a status slot: an animated equalizer bars icon when it's the current song, and a ⬇ check badge when downloaded. Also **highlight the currently playing row** (title in brand green) in every list.

### 3.5 Light-mode bugs · **Medium**
- Favorites empty state is hard-coded `Colors.white38`, so it's **invisible in light mode** (`home_screen.dart:2343`).
- Recently Played fallback icon is hard-coded `Colors.white24` (`home_screen.dart:998`).
- Album/artist fallback icons have no colour, so they use the default theme colour, which is inconsistent.

---

## 4. Product thinking (retention)

### Add (in priority order)
1. **"Jump back in" row on Home.** Persisted recently played plus **resume position** for the last song. It's the strongest daily-return hook. **High**
2. **Real offline downloads with a data-saver mode.** For Nigerian users paying for data this is the main reason to choose your app over YouTube. Show size per song, a progress ring on the row, and "Downloaded" filters. **High**
3. **Follow artists, with push notifications for new releases.** Artist sheet → full **Artist page** with a Follow button. "New song from {artist}" is the highest-performing re-engagement notification in music apps, and it also serves your artist users. **High**
4. **Share to WhatsApp / Status with deep links.** The diaspora shares music in family groups. A share card (artwork plus title plus link that opens the app or store) is a free growth and return loop. **High**
5. **Lyrics translation (Nupe ↔ English).** A cultural differentiator for diaspora listeners and younger listeners learning the language. Show a "Lyrics" chip on Home cards that have them. **Medium**
6. **Queue / Up Next.** **Medium**
7. **Honest section names until you personalise.** "Made For You" is the latest uploads, so call it **New Releases**. "Popular This Week" sorts by all-time counts, so call it **Popular** or ask the backend for weekly counts. **Medium**
8. **Occasion collections:** wedding, naming ceremony, Sallah, Ramadan and similar collections that match how people actually look for Nupe music. **Medium**
9. Later: simple stats for artists (plays and downloads per song). The admin screen already has this data. **Low**

### Remove or hide until real
- Fake equalizer (or build a real one with `just_audio` + `AndroidEqualizer`, iOS needs a different approach)
- Hard-coded notifications and the always-on avatar red dot
- "Go Premium" tile (until there's a plan behind it)
- "Recently Added ▾" fake sort
- Splash fake loading lines
- Theme toggle in the Home header. It's duplicated in Settings, and that prime spot is better used by a notifications bell once notifications are real.
- Library "Songs" sub-tab

---

## 5. Mobile best practices

### Thumb zone
- Primary actions are already in the bottom half (nav, mini player, player controls). Good.
- Filter/tune button on Home is top-right, which is fine for a secondary action.
- **Tap targets below 48dp/44pt:** mini-player prev/next (`constraints: BoxConstraints()`, which removes the minimum and leaves ~24px), "See all" links (~16px tall), the "Forgot Password?" button (`shrinkWrap`), Library sub-tab text, and the song-row play circle (36px). Wrap them in at least `48×48` hit areas. The visual size can stay the same.

### Loading states
- Replace `CircularProgressIndicator` in Home rows with **skeleton cards** in the same shapes and sizes.
- **Bug:** "Made For You" shows a spinner **forever** when the list is empty or loading failed (`home_screen.dart:1227`).
- Artwork: use `cached_network_image` with a brand-tinted placeholder and a fade-in.

### Empty states (each one needs an action)
| Screen | Today | After |
|---|---|---|
| Playlists | List is just empty | "No playlists yet" plus **Create playlist** button |
| Liked | "No favorite songs yet." (invisible in light) | Heart illustration, "Tap ♥ on any song", **Browse popular** |
| Downloads | "Your downloaded music will appear here." | "Listen without data" plus **Find songs to download** |
| Add to Playlist sheet | "Create one first!" | Inline **+ New playlist** row at the top |
| Lyrics | "Lyrics not available" | Keep it, and add "Know the words? Send lyrics" later (community) |

### Error states
- `loadMusic()` failures have **no visible state** on Home. Add an inline error card with **Retry**.
- Add an **offline banner** (`connectivity_plus`): "You're offline · Showing downloads", which links to Downloads.
- Auth errors appear as bottom snackbars **behind the keyboard**. Show them inline above the submit button.
- Playback failures (bad URL, network drop) currently give no feedback. Show a toast and skip to the next song.

### Accessibility
- There are **zero `Semantics` labels** in the app. The main Play/Pause buttons are `GestureDetector`s with no label, so screen readers announce nothing. Use `IconButton` (with `tooltip`) or wrap them in `Semantics(button: true, label: 'Play')`.
- Add `tooltip` to every icon-only button (shuffle, repeat, next, prev, more, filter).
- Use `AutofillGroup` plus `autofillHints` on login and register, and `textInputAction: next/done`.
- The email regex rejects valid addresses (TLDs longer than 4 characters, `+` aliases). Loosen it.
- Respect **Reduce Motion**: the splash and onboarding run continuous rotations and pulses. Check `MediaQuery.disableAnimationsOf`.

### Performance (important for low-end Android)
- **The whole Home tree rebuilds every time playback position updates.** `PlayerController` calls `notifyListeners()` on every position tick, and `HomeScreen`, `_HomeTabView`, `_SearchTabView`, `_LibraryTabView` and `_ProfileTabView` all `watch` it, so every list re-filters and re-sorts several times per second while music plays. Fix: expose position via a separate `ValueNotifier`/`Stream`, and use `Selector`/`context.select` for `currentSong` and `isPlaying`. **High**
- Several `BackdropFilter` blurs (nav, mini player, auth card) plus 120–130px blur shadows for the orbs are GPU-heavy. Keep the look, but render the orbs as a single `RadialGradient` background (or a pre-rendered image) instead of huge `BoxShadow`s.
- Request **sized artwork from Cloudinary** (`/w_200,h_200,c_fill,f_auto,q_auto/` for thumbnails, `w_800` for the player) and set `cacheWidth` on images. This cuts data use and memory a lot.
- Persist and cache the catalogue so Home renders instantly from cache, then refreshes.

---

## 6. Screen-by-screen: before → after

### Splash
| Before | After | Priority |
|---|---|---|
| ~3s to content, fake status text | ≤1s: logo animation while `tryAutoLogin`, then fade 300ms | Medium |
| Continuous animations ignore Reduce Motion | Static logo when reduce-motion is on | Low |
| *Keep:* tricolor wordmark, orbs, ring animation | | |

### Onboarding
| Before | After | Priority |
|---|---|---|
| Copy promises EQ and "local offline tracks" | Copy for real features: heritage, offline/data-saver, synced lyrics | Medium |
| Ends at the Auth wall | Ends at Home (guest can browse), or optional "Pick 3 artists" | High |
| Slide description 14px at 60% white | 15px at 70% white | Low |
| *Keep:* per-slide colour, Skip, vinyl illustration | | |

### Auth
| Before | After | Priority |
|---|---|---|
| Errors in snackbar behind the keyboard | Inline error text above the button | Medium |
| No autofill, no `textInputAction` | `AutofillGroup` plus hints, Next → Done flow, submit on Done | Medium |
| "Forgot Password?" tiny tap target | 48dp hit area | Low |
| "Continue as Guest" leads to a dead end | Guest gets the full browse/stream experience | High |
| *Keep:* glass card, segmented Login/Register, gradient CTA, loading state | | |

### Home
| Before | After | Priority |
|---|---|---|
| Search bar is a non-functional `TextField` | Read-only pill; tap → Search tab with keyboard open | High |
| Always-on red dot on avatar | Show it only when there are real unread items | High |
| "Recently Played" resets on restart | Persisted "Jump back in" with resume | High |
| "Made For You" = latest; spins forever if empty | Rename **New Releases**; skeleton then error/retry | Medium |
| "Popular This Week" uses all-time counts | Rename **Popular** or use weekly backend data | Medium |
| Category row duplicates Library | Discovery shortcuts (genres/occasions) | Medium |
| Category labels 10px | 12px | Medium |
| Theme toggle in header | Remove (it's in Settings) | Low |
| Tapping a Made For You card jumps into the full player | Play and show mini player only | Medium |
| *Keep:* greeting, filter sheet with active-dot, card styles, section rhythm | | |

### Search
| Before | After | Priority |
|---|---|---|
| Browse grid = albums styled as categories | Real categories (genre/occasion), with Albums as their own row | Medium |
| No recent searches | Show the last 5 searches plus "Trending" when the query is empty | Medium |
| Song tap opens the full player | Play plus mini player | Medium |
| Matching is substring and case-insensitive only | Also ignore diacritics/tones (important for Nupe spellings) | Medium |
| *Keep:* chips, See All → chip, no-results state | | |

### Library
| Before | After | Priority |
|---|---|---|
| Playlists can't be opened | Playlist detail page (reuse album sheet design: cover, Play All, Shuffle, rows) | High |
| 6 sub-tabs, Favorites twice | Playlists · Liked · Downloads · Artists · Albums | Medium |
| Fake "Recently Added ▾" sort | A working sort menu, or remove it | High |
| Sub-tab text 36px tall | Pill chips with ≥40px height (match Search chips) | Medium |
| Empty states with no action | Action buttons (see §5) | Medium |
| Purple favorites cover | Brand-red heart cover | Low |
| *Keep:* create-playlist card, delete/clear confirmations | | |

### Mini player
| Before | After | Priority |
|---|---|---|
| Prev/next ~24px tap targets | 44–48px hit areas (same icon size) | High |
| Blue on dark = low contrast | Dark-mode blue tint or tricolor | Medium |
| No gestures | Swipe up → player; swipe left/right → next/prev | Low |
| Hard-coded `bottom: 92` | Computed from nav height plus safe-area inset | High |
| *Keep:* glass style, 2px progress line, layout | | |

### Player
| Before | After | Priority |
|---|---|---|
| App bar title "Song by Artist" duplicates the large title | Show context instead: "Playing from: {Album / Playlist / Search}" | Medium |
| Volume, Lyrics and Heart crowd the app bar | App bar: ⌄ · context · ⋯ (share, add to playlist, go to artist, download). Heart moves next to the song title, which is where users expect it | Medium |
| Lyrics is just an icon toggle | Also a "Lyrics" pill under the artwork when available, or swipe left on the art | Medium |
| No queue | Queue button next to repeat | Medium |
| No swipe-down dismiss | Add it | Medium |
| Play/Pause has no semantics or ripple | `Semantics` plus `InkWell` | High |
| Progress track invisible in dark mode | Dark-mode blue tint | High |
| Artist name not tappable | Tap → Artist page | Medium |
| *Keep:* big rounded artwork, tricolor play button, lyric sync and fade | | |

### Settings / Profile
| Before | After | Priority |
|---|---|---|
| Fake EQ | Hide until real | High |
| Fake notifications | Real notifications feed, or hide it | High |
| "Go Premium" does nothing | Hide until there's an offer | High |
| Storage used = fake 245 MB per song | Real file sizes | High |
| Clear downloads with no confirmation | Confirm dialog showing size | Medium |
| Download location shows SD Card on iOS | Platform-aware | Low |
| Sleep timer quits the app | Fade out and pause | High |
| *Keep:* grouped card sections, green section headers, adaptive switches | | |

---

## 7. Developer notes (makes all of the above cheaper)

- **One design system file.** Brand colours are redefined in 7 files, and `isDark ? … : …` colour logic is repeated hundreds of times. Create `AppColors` plus a `ThemeExtension<NupeColors>` (text, subtitle, surface, surfaceAlt, border, brandBlueOnDark) and an `AppText` scale. Then the contrast and typography fixes are one-line changes.
- **One `ArtworkImage` widget.** The http-vs-asset-vs-fallback image block is copy-pasted ~15 times. One widget with caching, sizing, placeholder and fallback icon fixes loading, data use and light-mode bugs everywhere.
- **One `openPlayer(context)` helper.** The slide-up `PageRouteBuilder` is duplicated ~8 times.
- **Split `home_screen.dart` (5,553 lines)** into `home_tab.dart`, `search_tab.dart`, `library_tab.dart`, `profile_tab.dart` and `sheets/`.

---

## 8. Prioritized checklist

### 🔴 High: do first (trust, retention, store approval)
- [ ] Implement real downloads (file to disk, progress, real size, offline playback); enforce Wi-Fi-only
- [ ] Remove or hide the fake equalizer (it currently changes playback speed)
- [ ] Sleep timer: fade and pause instead of `exit(0)`
- [ ] Add playlist detail screen (tile `onTap`)
- [ ] Wire the Home search bar to the Search tab
- [ ] Remove placeholder content: fake notifications, always-on red dot, Premium tile, "Recently Added" sort, fake "See all" snackbar
- [ ] Fix "Add to Playlist" sheet layout crash and add inline "New playlist"
- [ ] Persist Recently Played, add a "Jump back in" row with resume position
- [ ] Let guests browse and stream; gate only download, like and playlist behind a soft sign-up sheet
- [ ] Fix rebuild storm: separate position updates from `PlayerController` listeners
- [ ] Safe-area-aware nav bar and mini player positioning
- [ ] Dark-mode contrast: subtitles to 65% white; lighter brand-blue tint for sliders, progress and mini-player button
- [ ] Minimum 48dp tap targets (mini-player prev/next, See all, Forgot password, sub-tabs)
- [ ] `Semantics`/tooltips on all icon-only controls, especially Play/Pause
- [ ] Error state with Retry on Home; fix the infinite spinner in Made For You

### 🟡 Medium: next sprint (polish and engagement)
- [ ] Typography token scale; nothing under 12px; test at 1.3× text size
- [ ] Consistent tap-to-play behaviour (play and mini player; don't auto-open full player)
- [ ] Correct "See all" destinations
- [ ] Library tabs → Playlists · Liked · Downloads · Artists · Albums; merge the two Favorites
- [ ] Home category row → discovery shortcuts
- [ ] Rename "Made For You" → New Releases; "Popular This Week" → Popular (or real weekly data)
- [ ] Skeleton loaders; `cached_network_image` plus Cloudinary-sized thumbnails
- [ ] Empty states with actions (Playlists, Liked, Downloads)
- [ ] Offline banner with link to Downloads
- [ ] Player: swipe-down dismiss, Queue, Share, "Playing from" context, ⋯ menu, tappable artist
- [ ] Artist page with Follow plus new-release push notifications
- [ ] Share to WhatsApp with deep links
- [ ] Splash: drop artificial delay (≤1s)
- [ ] Onboarding copy matches real features; end at Home
- [ ] Auth: inline errors, autofill, keyboard actions, looser email regex
- [ ] Confirm before clearing downloads
- [ ] Fix light-mode hard-coded colours (Favorites empty state, fallback icons)
- [ ] Search: recent searches, diacritic-insensitive matching
- [ ] Extract `AppColors`/`ThemeExtension`, `ArtworkImage`, `openPlayer()`; split `home_screen.dart`

### 🟢 Low: nice to have
- [ ] Standardise corner radii (12/16/24/32) and add grab handles to all sheets
- [ ] Brand-red Liked Songs cover instead of purple
- [ ] Remove theme toggle from Home header
- [ ] Mini-player swipe gestures
- [ ] Reduce Motion support on splash and onboarding
- [ ] Replace blur-shadow orbs with radial gradients (GPU cost)
- [ ] Hide SD Card option on iOS
- [ ] Lyrics translation (Nupe ↔ English)
- [ ] Occasion collections (wedding, naming, Sallah, Ramadan)
- [ ] Artist stats for uploaders

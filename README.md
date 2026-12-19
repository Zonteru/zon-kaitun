# Zon Kaitun — hub kaitun tanpa key

Hub Luau satu file untuk **game kaitun** (auto-farm) di Roblox. Tanpa key, tanpa `script_key`, tanpa gate `Premium`, tanpa dependency luar. Jalan di Delta / Xeno / Wave / Solara dan executor mobile/PC sejenis.

## Cara pakai

Paste satu baris ini di executor (saat sudah masuk game):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/zon-kaitun/main/zon_kaitun.lua"))()
```

Urutan singkat:

1. Masuk ke salah satu game yang didukung dan tunggu sampai **selesai loading** (hub menunggu `game:IsLoaded()`).
2. Execute script di atas.
3. Hub membaca `game.PlaceId` / `game.CreatorId`, mencocokkan dengan tabel `GAMES`, lalu mengambil script game itu dari folder `scripts/` di repo ini dan menjalankannya.
4. Muncul notifikasi `Memuat <game> ...` lalu `<game> aktif` kalau berhasil. Kalau game belum didukung, muncul daftar game yang didukung.
5. Kalau script game sudah aktif, **jangan execute hub dua kali** — run kedua di-skip otomatis (`getgenv().ZonKaitunRunning`).

## Game yang didukung

| Game | PlaceId | CreatorId (grup) | Script |
|---|---|---|---|
| Meme Sea | `10260193230` | `15403828` (Meme Sea Group) | `scripts/memesea.lua` |
| Anime Adventures | `8304191830` | `10611639` (Gomu) | `scripts/aa.lua` |
| Anime Last Stand | `12886143095` | `12229756` ([B:S] ALS Team) | `scripts/hecker.lua` |
| Anime Eternal | `90462358603255` | `34873522` (New ProjectR) | `scripts/hecker.lua` |
| Anime Pixel Legends | `127888232241302` | `52278791` (FairsGames) | `scripts/apl.lua` |

Pencocokan pakai **PlaceId atau CreatorId** — jadi semua place di grup yang sama (test place, sub-place, dll) ikut kena selama CreatorId-nya sama.

## Fitur hub

| Bagian | Fungsi |
|---|---|
| `GAMES` | Tabel game: `id`, `name`, `script`, `placeIds`, `creatorIds`. |
| Deteksi otomatis | `game.PlaceId` lalu `game.CreatorId` (grup/user id). |
| `getgenv().ZonKaitunForce` | Paksa pilih game by `id`, contoh `getgenv().ZonKaitunForce = "memesea"` — berguna di test place / place yang tidak ketahuan. |
| Retry | Gagal fetch / hasil kekecilan / compile error / runtime error → dicoba ulang sampai `maxRetries` (default 2 kali tambahan, jeda 1,5 dtk). |
| Error page guard | Response < 200 byte dianggap error page (bukan script) dan tidak di-compile. |
| Anti double-run | `getgenv().ZonKaitunRunning` — run kedua di-skip. Kalau gagal, flag di-reset supaya bisa execute ulang. |
| Notifikasi | `StarterGui:SetCore("SendNotification", ...)` + log `[Zon Kaitun]` di console. |
| `getgenv().ZonKaitunVersion` | Versi hub yang sedang jalan (`v1`). |

Semua pengaturan ada di `CONFIG` dan `GAMES` di bagian atas `zon_kaitun.lua`.

## Cara kerja singkat

- **Deteksi** — `findGame()` mencocokkan `game.PlaceId` / `game.CreatorId` ke tabel `GAMES`. Kalau ketemu, hub tahu path script-nya (`scripts/...`).
- **Fetch** — `game:HttpGet(CONFIG.baseUrl .. g.script .. "?v=<os.time>-<attempt>")`. `baseUrl` mengarah ke `raw.githubusercontent.com/Zonteru/zon-kaitun/main/`. Query `?v=` berubah tiap percobaan supaya cache CDN/executor (5 menit) tidak menyajikan script game versi lama setelah update.
- **Load** — `loadstring(src, "=ZonKaitun_" .. g.id)()` dibungkus `xpcall` + traceback, jadi error script game dilaporkan ke console dan notifikasi, bukan diam-diam mati.
- **Tidak ada key** — hub tidak membaca `script_key`, tidak ada validasi key, tidak ada `Premium`, tidak ada link invite Discord. Semua game di tabel langsung jalan.

## Tambah game / ganti script

Tambah game — tambahkan entri di `GAMES` (bagian atas `zon_kaitun.lua`):

```lua
{
    id = "nama_game",
    name = "Nama Game",
    script = "scripts/nama_game.lua",
    placeIds = { 1234567890 },
    creatorIds = { 987654321 }, -- opsional
},
```

Ganti script game — timpa file di `scripts/` (nama file disesuaikan dengan entri `script`), tidak perlu rilis ulang hub. Contoh: update `scripts/memesea.lua` → cukup push file itu.

Script game di `scripts/` adalah script kaitun yang sudah jalan untuk tiap game. Tiga pertama (`memesea.lua`, `aa.lua`, `hecker.lua`) sumbernya `Memesea`, `AA`, `hecker)` dari repo `yutv2e` dan masih terproteksi (MoonSec V3 / Luraph). `apl.lua` untuk Anime Pixel Legends adalah script **Naree DIWA** (sumber: repo `gametvza-cmd/apl_kaitun_ui.luau`, file `Anime Pixel Legends.lua`) — source Luau polos, ±158 KB, tanpa key, dan jalan mandiri: auto speed, skip tutorial, auto redeem code, klaim daily/quest/achievement/index, auto team & scroll, awaken + craft ore, dupe, roll summon (mythic/soul king/snipe), crest, gear + jual gear, story/infinite/raid loop, auto taiyaki, plus UI pengaturan. Keempatnya **tidak punya sistem key**; hub hanya merutekan `loadstring` ke file itu, jadi selama file tidak rusak script jalan seperti biasa.

Catatan `apl.lua`: script-nya punya reporter telemetry opsional ke `localhost:27968` (dashboard MyRam) yang dibungkus `pcall` — kalau tidak ada yang listen di lokal, dia diam saja dan tidak mengganggu kaitun. Script ini juga memakai `getconnections`/`firesignal`/`gethui`/`VirtualUser` (executor standar); di executor yang tidak menyediakan fungsi itu bagian tersebut di-skip lewat `pcall`.

**Patch kompilasi:** versi asli Naree DIWA menaruh ±205 `local` di main chunk, sehingga di Luau executor yang lebih lama (mis. Delta) gagal compile dengan `Out of local registers when trying to allocate`. Di `scripts/apl.lua`, bagian UI + runtime (mulai komentar `-- 9. NAREE DIWA Pixel UI` sampai akhir) dibungkus `local function __zonRunNareeUI() ... end` lalu dipanggil `__zonRunNareeUI()`. Logika tidak diubah: main chunk sekarang hanya ±100 local dan fungsi UI ±108 local, keduanya di bawah batas 200 local/255 register per fungsi. Sudah dicek `luau-compile --null scripts\apl.lua` → exit 0.

**Terjemahan:** semua komentar dan teks UI di `scripts/apl.lua` yang aslinya berbahasa Thai sudah diterjemahkan ke bahasa Inggris (109 baris, hanya teks komentar/string — kode, key config, dan identifier tidak berubah).

**Kaitun (fitur tambahan di `scripts/apl.lua`):** karena script APL milik Yuto Hub sudah mati (loader Luarmor mengembalikan halaman HTML, tidak ada arsip), fitur kaitun-nya di-porting ke script APL ini dari referensi hub lain (`zinoos_apl.luau` dan `x2kotaro_apl.lua`). Semua fitur diatur dari tombol **KAITUN** di panel terpisah (`ZonKaitunPanel`, DisplayOrder 951, di atas UI Naree) atau lewat config `KAITUN_*` di `DEFAULT_CONFIG`. **RightShift** menyembunyikan/menampilkan kedua UI.

Fitur yang ada:

- Master switch `KAITUN_MODE` (menyalakan semua fitur/mode Kaitun sekaligus).
- Mode (Kaitun ambil alih kontrol battle; `stepBattleModes` Naree di-skip selama mode Kaitun aktif): **Boss Rush** (cek power aman `1.3x` rekomen, opsi berhenti setelah N bos), **Element Rush** (tim per elemen terkuat, swap tim lalu dibalikin, pakai Elemental Key opsional, jeda 1 jam/butuh +5% power setelah kalah), **World Boss** (join lagi tiap boss masih muncul; berhenti nge-farm kalau target bag berikutnya dan top-10 sama-sama tidak tercapai), **Guild Boss** (klaim loot, sisa fight disimpan untuk tier berikutnya selama masih >2 jam, pakai tim terkuat), **Dungeon solo** (draft fighter terkuat, weapon dengan hit terbesar, boon terbaik `chest > revive > surge > atk > bars > hp > ...`, auto attack/ult/skill/dodge sesuai giliran), dan **Story replay** untuk stage 1–2 bintang (power `>= rec * 1.2`).
- Ekstra: free x10 summon harian, klaim Index milestone + offline + buka World Boss bag, hatch egg/beast, fuse pets, ramen (masak sesuai stok, makan kalau sisa buff ≤5 menit; taiyaki tetap diurus Naree), tavern (collect + kirim hero non-tim), guild (check-in, chest, klaim boss, quest/milestone, bag, token shop dengan reserve; Elemental Key dibeli duluan kalau Element Rush sudah bisa), bond focus ke hero paling dekat level berikutnya, revive token saat layar ReviveUI terbuka di boss fight (tidak di gelombang biasa), target prioritas `LOWEST_HP` / `BOSS_FIRST` (default `OFF`), Infinite wave reset, limit break pakai dupe, reforge ore (ambil roll hanya kalau nambah power, gain minimal 40, maks 6 roll), craft Legendary (150 fragmen), craft Mythic pakai token.
- Performa: FPS cap, low graphics (QualityLevel `Level01` + shadow mati + air tenang; semuanya dipulihkan saat dimatikan), white screen AFK, auto rejoin saat disconnect (`GuiService.ErrorMessageChanged` → `TeleportToPlaceInstance`), auto execute hub setelah teleport (`queue_on_teleport`).
- Webhook Discord: URL harus host Discord `/api/webhooks/...`; laporan statistik tiap N menit dan alert event (Rush / Element Rush / Guild Boss / story replay selesai).

Default yang menyala tanpa `KAITUN_MODE`: free summon, extra claims + World Boss bag, webhook stats/events (tidak ngirim apa-apa sampai URL diisi). Mode-mode lain default mati. **Story Replay default mati** supaya loop story/infinite/raid bawaan Naree tetap jalan sampai salah satu mode Kaitun dinyalakan sengaja. Selama mode Kaitun aktif, Naree tidak menjalankan story/raid/infinite-nya, dan `stepAutoTeam`/`stepAutoGear` ditahan saat Kaitun mengganti tim (tim dikembalikan seperti semula setelah run selesai).

Yang belum di-porting karena bentuk remote/module-nya tidak ketemu di referensi: "Multi Player Setup", "Free New Board" (Tavern), dan "Auto Gear Abilities" (key config `KAITUN_AUTO_GEAR_ABILITIES` masih ada tapi belum melakukan apa-apa).

Catatan: fitur-fitur ini ditulis dari referensi dan belum diuji di Roblox asli. Nama modul/remote mengikuti `Shared`/`Client` yang dipakai Naree (`BossRush`, `ElemRush`, `Elements`, `WorldBoss`, `Tavern`, `Guild`, `TokenShop`, `Bond`, `Dungeon`, `ServerClock`, `ReviveUI`, `Field`, `DungeonUI`); kalau game mengubah API itu, panggilannya dibungkus `pcall` dan dilewati.

## Update script dan cache URL

URL-nya tetap satu ini selamanya, nggak perlu diganti-ganti:

```text
https://raw.githubusercontent.com/Zonteru/zon-kaitun/main/zon_kaitun.lua
```

`raw.githubusercontent.com` nge-cache file ±5 menit (cache-control 300 detik). Hub menambahkan query `?v=<os.time>-<attempt>` ke URL script game, jadi fetch script game selalu dapat versi terbaru (dan retry pakai `?v=` baru). Yang masih bisa kena cache ±5 menit cuma file hub sendiri `zon_kaitun.lua` setelah hub di-update — tunggu sebentar lalu execute ulang, URL-nya tetap sama.

## Struktur repo

```text
zon-kaitun/
  zon_kaitun.lua        hub (single file)
  scripts/
    memesea.lua         Meme Sea
    aa.lua              Anime Adventures
    hecker.lua          Anime Last Stand + Anime Eternal
    apl.lua             Anime Pixel Legends (Naree DIWA)
  test/
    run.ps1             runner lokal
    mock.lua            mock executor (game, HttpGet, StarterGui, task, getgenv, loadstring)
    drive.lua           assert perilaku hub
  README.md
```

## Test lokal (opsional)

Di Windows, folder `test/` berisi mock executor untuk menguji logika hub tanpa Roblox:

```powershell
powershell -ExecutionPolicy Bypass -File test\run.ps1
```

Output akhirnya `52 passed, 0 failed` kalau semua oke. Ini hanya menguji logika hub (deteksi PlaceId/CreatorId, pemilihan script, retry, error page, compile error, force override, anti double-run, tunggu `IsLoaded`), bukan koneksi ke server game asli.

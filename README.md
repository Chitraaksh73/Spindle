<div align="center">

# Spindle

**Your iPhone, as an iPod Classic.**
Spin a real click wheel to play your Apple Music library.

<img src="docs/images/hero.png" alt="Spindle in Black, Bordeaux, Twilight, Ocean and Silver" width="780">

[Install](#install) · [How to use](#how-to-use) · [Make it yours](#make-it-yours) · [Lock it](#lock-it-like-a-real-ipod) · [Help](#help)

**Two ways to install:** build it free with Xcode ([step-by-step below](#install)), or **sideload** [`Spindle.ipa`](../../releases/latest) with Sideloadly, AltStore or any sideloading tool.

</div>

---

## A look around

<div align="center">
<img src="docs/images/screens.png" alt="Spindle's home screen with album art, Music menu, Search with the letter wheel, and Font settings" width="780">
</div>

---

## What you need

- 💻 A **Mac** with a recent version of macOS and plenty of free space (Xcode is big)
- 📱 An **iPhone** on iOS 16 or newer, and its **cable**
- 🎵 Songs in your **Apple Music library** (songs you've added in the Music app)
- 🆓 Your **Apple ID**. Spindle is free, and so is everything below.

Setup takes about 20 minutes, plus the time it takes to download Xcode.

---

## Install

You'll use **Xcode**, Apple's own free app for building iPhone apps. Your iPhone and your Apple ID stay with Apple the whole time.

> 💡 **Already sideload apps** with Sideloadly, AltStore or similar? Grab the unsigned **`Spindle.ipa`** from [Releases](../../releases/latest) and install it with your tool. Everyone else, follow the steps below.

### Step 1 · Get Xcode

On your Mac, open the **App Store**, search for **Xcode**, and click **Get**.
It's a large download, so leave it running and come back when it's done. Then open Xcode once, and click **Install** if it asks to add components.

<img src="docs/images/step-1-xcode.png" alt="App Store, search Xcode, Get" width="780">

### Step 2 · Download Spindle

At the top of this page, click the green **Code** button → **Download ZIP**.
Find the downloaded file in your **Downloads** folder and double-click it to unzip.

<img src="docs/images/step-2-download.png" alt="Green Code button, Download ZIP, unzip it" width="780">

### Step 3 · Add your Apple ID to Xcode

In Xcode's menu bar, choose **Xcode → Settings → Accounts**. Click **+**, choose **Apple ID**, and sign in.

<img src="docs/images/step-3-account.png" alt="Xcode Settings, Accounts, plus Apple ID" width="780">

### Step 4 · Open Spindle

Open the unzipped **Spindle** folder and double-click **`Spindle.xcodeproj`**. It opens in Xcode.

<img src="docs/images/step-4-open.png" alt="Spindle folder, double-click Spindle.xcodeproj" width="780">

### Step 5 · Sign it with your name

1. In Xcode's left sidebar, click the blue **Spindle** icon at the very top.
2. Under **TARGETS**, click **Spindle**, then open the **Signing & Capabilities** tab.
3. Set **Team** to your name. It will say *(Personal Team)*.
4. Change **Bundle Identifier** to something only you would use, like **`com.yourname.spindle`**: no spaces, all lowercase.

<img src="docs/images/step-5-sign.png" alt="Signing and Capabilities, Team, your name" width="780">

### Step 6 · Turn on Developer Mode on your iPhone

On your iPhone, open **Settings → Privacy & Security → Developer Mode** and switch it **on**. The iPhone restarts; afterwards, tap **Turn On** and enter your passcode.

<img src="docs/images/step-6-devmode.png" alt="Settings, Privacy and Security, Developer Mode, On" width="780">

<sub>Don't see Developer Mode? Plug your iPhone into the Mac first (Step 7), then look again.</sub>

### Step 7 · Plug in and press Run

1. Connect your iPhone to the Mac with the cable and unlock it. If it asks, tap **Trust**.
2. At the top of Xcode, click the device name and choose **your iPhone**.
3. Press the **▶ Run** button at the top left, or **⌘R**.

The first time takes a few minutes. If your Mac asks for your password, type your Mac password and click **Always Allow**.

<img src="docs/images/step-7-run.png" alt="Plug in iPhone, choose your iPhone, press Run" width="780">

### Step 8 · Trust yourself on the iPhone

The first time, your iPhone says **"Untrusted Developer"**. Open **Settings → General → VPN & Device Management**, tap your Apple ID, then tap **Trust**.

<img src="docs/images/step-8-trust.png" alt="Settings, General, VPN and Device Management, Trust" width="780">

### Step 9 · Open Spindle

Tap the Spindle icon on your Home Screen. When it asks about Apple Music, tap **Allow**.

<img src="docs/images/step-9-music.png" alt="Tap Allow when Spindle asks to access Apple Music" width="780">

**That's it. 🎉 Your iPod is ready.**

### Keep it working: once a week

Apple lets apps installed with a free Apple ID run for **7 days**. After that, Spindle won't open until you renew it: plug the iPhone in, open `Spindle.xcodeproj`, and press **▶ Run** again. It takes a minute, and your settings stay.

<img src="docs/images/renew.png" alt="Every 7 days, plug in and press Run" width="780">

---

## How to use

Everything works with your thumb on the wheel, just like the real thing.

<img src="docs/images/controls.png" alt="Click wheel: MENU goes back, next and previous skip songs, centre selects, play/pause, spin to scroll and change volume" width="780">

| To do this | Do this |
|---|---|
| **Scroll** through a menu | Spin the wheel. Clockwise goes down. |
| **Open** something | Press the **centre button**, or tap the row on the screen |
| **Flip through covers** | Albums and song lists show as **Cover Flow**. Spin to slide through the covers, then press the centre button (or tap the middle cover) to open or play it. Tap a side cover to jump to it. |
| **Go back** | Press **MENU** |
| **Play / pause** | Press **▶❚❚** at the bottom of the wheel |
| **Next / previous song** | Press **⏭** or **⏮** |
| **Change the volume** | On *Now Playing*, spin the wheel |
| **Jump to a part of a song** | On *Now Playing*, tap or drag the time bar |
| **Fine-tune where you are in a song** | On *Now Playing*, press the centre button, then spin. Each click moves 1 second. |
| **See live lyrics** | On *Now Playing*, **hold the centre button**, or tap the album art. The lyrics scroll with the song; spin to scroll them yourself. Hold again or press **MENU** to go back. |
| **Find a song** | Home → **Search**. Tap the box to type, or spin through the letters and press the centre button |
| **See what's playing** | On the home screen, tap the album cover on the right |

<img src="docs/images/coverflow.png" alt="Cover Flow: album covers in a 3D row, spin to flip through them" width="780">

<img src="docs/images/lyrics.png" alt="Live lyrics: hold the centre button on Now Playing, lines light up as the song plays" width="780">

When **Shuffle** or **Repeat** is on, a small icon shows in the top bar. The battery turns **green** while charging, **yellow** in Low Power Mode and **red** when it's low.

Your music keeps playing when you lock the phone or open another app. The lock screen, Control Center and AirPods controls all work too.

---

## Make it yours

Open **Settings** on the Spindle home screen:

| Setting | Choices |
|---|---|
| **Body** | Black · Graphite · Silver · Pearl · Midnight · Twilight · Ocean · Bordeaux · Champagne · Rosé · Gold Leaf |
| **Body → Custom** | Pick your own two colours and a gradient style: Solid, Vertical, Horizontal, Diagonal or Radial |
| **Font** | Helvetica · Myriad · Rounded · Grotesk · Serif · Mono · Pixel |
| **Clicker** | Haptic · Sound · Both · Off |
| **Shuffle** | Off · Songs |
| **Repeat** | Off · One · All |

The click wheel changes colour to match the body.

---

## Lock it like a real iPod

Want your iPhone to stay on Spindle and nothing else? iPhone has a built-in feature for this called **Guided Access**.

**Set it up once:** Settings → Accessibility → **Guided Access** → turn it **on** → **Passcode Settings** → set a passcode (and turn on Face ID).

<img src="docs/images/lock.png" alt="Triple-click the side button to start Guided Access; Spindle's switch shows locked or unlocked" width="780">

- **Lock:** open Spindle, **triple-click the side button**, then tap **Start**.
- **Unlock:** triple-click again, use Face ID, then tap **End**.
- The little switch at the top of Spindle turns **orange** while it's locked.

> 💡 Even easier: Settings → Accessibility → Touch → **Back Tap** → Double Tap → **Guided Access**. Then just tap the back of your phone twice.

---

## Help

<details>
<summary><b>Spindle stopped opening</b></summary>

It's been 7 days. Plug your iPhone in, open `Spindle.xcodeproj`, and press **▶ Run**.
</details>

<details>
<summary><b>Xcode shows a red error about the "bundle identifier" or "provisioning profile"</b></summary>

Someone already uses that Bundle Identifier. Go back to **Step 5** and change it to something more unique, like `com.yourname.spindle2`, then press **▶ Run** again.
</details>

<details>
<summary><b>I can't choose my iPhone at the top of Xcode</b></summary>

Unlock the iPhone, tap **Trust** if asked, and check Developer Mode is on (Step 6). If Xcode says it's "preparing" the iPhone, wait a few minutes. That only happens the first time.
</details>

<details>
<summary><b>I don't see any songs</b></summary>

Spindle shows songs in your Apple Music **library**. In the Music app, find a song or album and tap **+** (Add to Library), and it appears in Spindle a moment later.
Also check **Settings → Privacy & Security → Media & Apple Music → Spindle** is on.
</details>

<details>
<summary><b>A song shows up but won't play</b></summary>

Songs you haven't downloaded stream from Apple Music, which needs an active Apple Music subscription and an internet connection. Downloaded songs work offline.
</details>

<details>
<summary><b>Lyrics say "No lyrics found"</b></summary>

Apple doesn't let other apps use Apple Music's lyrics, so Spindle gets them from <a href="https://lrclib.net">LRCLIB</a>, a free, volunteer-made lyrics library. Popular songs are usually there; some songs, especially regional ones, aren't yet. Lyrics need an internet connection the first time you open them for a song.
</details>

<details>
<summary><b>The wheel doesn't change the volume</b></summary>

The wheel only controls volume on the <i>Now Playing</i> screen. Everywhere else it scrolls. Also check your iPhone isn't on silent.
</details>

---

## How it's built

SwiftUI, iOS 16+. Playback runs through `MPMusicPlayerController.applicationQueuePlayer`, so Apple Music streaming, downloads, background audio and lock-screen controls come built in.

| File | What it does |
|---|---|
| `PodController.swift` | Menus, navigation, wheel input, settings |
| `ClickWheel.swift` | Rotation and button detection, wheel drawing |
| `LCDView.swift` | The screen: menus, Cover Flow, search, now playing, lyrics |
| `Lyrics.swift` | Finds timed lyrics on LRCLIB |
| `MusicLibrary.swift` / `PodPlayer.swift` | Apple Music library and playback |
| `Theme.swift` | Body finishes, wheel tint, fonts |
| `ContentView.swift` | Layout from iPod Classic proportions |

**Privacy:** Spindle has no account, no ads and no tracking. The only thing it sends anywhere is the playing song's title, artist, album and length to [lrclib.net](https://lrclib.net), and only when you open its lyrics.

---

<div align="center">
<sub>
Code: MIT License (see <a href="LICENSE">LICENSE</a>) · Fonts: SIL Open Font License (see <a href="FONT-LICENSES.txt">FONT-LICENSES.txt</a>)<br>
Spindle is an independent fan project, not made by or affiliated with Apple. iPod, iPhone, Xcode and Apple Music are trademarks of Apple Inc.
</sub>
</div>

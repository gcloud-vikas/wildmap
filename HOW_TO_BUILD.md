# How to build Wildmap yourself — step by step

This guide is written so that **anyone** can follow it, even with no computer knowledge.
Do the steps in order. Don't skip any.

There are two ways:

- **Way 1 — GitHub builds it for you (recommended).** No installing anything. It works from a phone or a computer,
  and it makes all three files: **APK** (Android phone), **AAB** (Google Play Store) and **IPA** (iPhone).
- **Way 2 — Build on your own computer.** More work. It makes the **APK** only.

Words used in this guide:
- **Repo** = this project's page on GitHub, where all the game files live.
- **APK** = the file you install on an Android phone.
- **AAB** = the file you upload to the Google Play Store (you can't install it directly).
- **IPA** = the file for iPhones.
- **Keystore** = the game's secret "signature" file (`wildmap.keystore`). Every version of the game must be signed
  with this **same** file, or phones refuse to update and old saves are lost. **Never lose it. Never put it in the repo.**
- **Keystore password** = the password for that file. Vikas has it. It is not written anywhere in the repo.

---

# Way 1 — GitHub builds it for you

## Part A — One-time setup: give GitHub the signature (do this only once)

GitHub needs two "secrets": the keystore turned into text (called **base64**), and the keystore password.
Secrets are hidden. Nobody can read them back, not even you, so the repo stays safe even though it is public.

### A1. Get the keystore as text (base64)

Pick **one** of these:

- **Easiest:** ask Claude in the Wildmap chat: *"send me the keystore as a base64 text file"*. You get a file
  `wildmap-keystore-base64.txt`. Open it and you see one very long line of letters and numbers. That line is what you need.
- **Windows computer:**
  1. Put `wildmap.keystore` on your Desktop.
  2. Press the **Windows key**, type `powershell`, and press **Enter**. A blue window opens.
  3. Copy this line, paste it into the blue window (right-click pastes) and press **Enter**:
     ```
     [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Desktop\wildmap.keystore")) | Set-Content "$HOME\Desktop\keystore-base64.txt"
     ```
  4. A file `keystore-base64.txt` appears on your Desktop.
- **Mac computer:**
  1. Put `wildmap.keystore` on your Desktop.
  2. Press **Cmd + Space**, type `terminal`, and press **Enter**.
  3. Paste this and press **Enter**:
     ```
     base64 -i ~/Desktop/wildmap.keystore -o ~/Desktop/keystore-base64.txt
     ```
- **Linux:** `base64 -w0 wildmap.keystore > keystore-base64.txt`

### A2. Put the two secrets into GitHub

1. Open the repo page on GitHub in a browser and sign in. On a phone, use **Desktop site** mode in the browser menu,
   because GitHub's mobile view hides Settings.
2. Near the top of the repo page, click **Settings** (the gear icon). If you don't see it, you're not signed in as
   the owner.
3. In the left menu, find **Secrets and variables** and click it, then click **Actions**.
4. Click the green button **New repository secret**.
5. In **Name**, type exactly: `WILDMAP_KEYSTORE_BASE64`
6. In **Secret**, paste the whole long line from step A1. Use "select all" in the text file, then copy.
   Don't add spaces or new lines.
7. Click **Add secret**.
8. Click **New repository secret** again.
9. **Name:** `WILDMAP_KEYSTORE_PASSWORD`
10. **Secret:** the keystore password.
11. Click **Add secret**.

You should now see both names in the list. Part A is done for ever. (If the repo moves to another account or
organisation, do Part A again there.)

---

## Part B — Make a build (do this every time you want a new version)

1. Open the repo page on GitHub.
2. Near the top, click **Actions**.
   - If it says workflows are disabled, click the green button to enable them.
3. On the left, click **Build Wildmap**.
4. On the right, click the grey button **Run workflow**. A small box opens:
   - **Use workflow from:** leave it as `main`.
   - **Version name:** type the new version, for example `0.13.0`.
     - It must be **bigger** than the last one, or phones won't install it as an update.
     - If you leave it empty, it uses the version written in the project.
   - **What to build:** choose
     - `android_desktop` → APK + AAB + Windows, Linux and macOS games (normal choice)
     - `android` → APK + AAB only
     - `desktop` → Windows, Linux and macOS games only
     - `all` → everything above + IPA
     - `ios` → IPA only
   - **Also publish a GitHub release:** leave it ticked. This puts the files on a download page.
5. Click the green **Run workflow** button.
6. After a few seconds a new line appears with a **yellow** dot. That means it's building.
   - Android takes about **10–20 minutes**. The iPhone part can take longer.
   - You can close the page and come back later.
7. When it finishes:
   - **Green tick ✓** = it worked. Go to Part C.
   - **Red cross ✗** = something went wrong. See "If something goes wrong" at the bottom.

## Part C — Download the files

1. Go back to the repo's main page.
2. On the right side, click **Releases**, or the version number under it (e.g. "Wildmap 0.13.0").
3. Under **Assets** you will see:
   - `Wildmap-0.13.0.apk`: the Android phone game
   - `Wildmap.apk`: the same game with a fixed name (see below)
   - `Wildmap-0.13.0.aab`: for the Google Play Store
   - `Wildmap-0.13.0-Windows.zip`, `Wildmap-0.13.0-Linux.zip`, `Wildmap-0.13.0-macOS.zip`: the computer games
     (plus the same with fixed names: `Wildmap-Windows.zip`, `Wildmap-Linux.zip`, `Wildmap-macOS.zip`)
   - `Wildmap-0.13.0-unsigned.ipa` or `Wildmap-0.13.0.ipa`: iPhone (only if you chose `all` or `ios`)

**Playing on a computer.** Unzip and start `Wildmap.exe` (Windows) or `Wildmap.x86_64` (Linux); on a Mac, unzip
and the first time right-click **Wildmap** → **Open** (it isn't signed with an Apple developer account, so macOS
asks once). Windows may show "Windows protected your PC" for the same reason: **More info** → **Run anyway**.
Keys: W A S D or arrows to walk/drive, mouse drag to look, Shift run, Space jump (brake when driving), Ctrl punch,
E or F enter/use, C sit, Q weapon, Tab or P phone, M or F5 menu, H horn, R radio, B brake, F11 full screen.
The on-screen buttons also work with the mouse.
4. Tap a file to download it.

**A link that always gives the newest game.** Copy your repo's address from the browser and add
`/releases/latest/download/Wildmap.apk` to the end. Example shape:
`https://github.com/YOUR-ACCOUNT/wildmap/releases/latest/download/Wildmap.apk`.
Share this with friends. It always downloads the newest version.

## Part D — Install the APK on an Android phone

1. Open the downloaded `Wildmap-….apk` (from the browser's downloads or the Files app).
2. If the phone says *"For your security, your phone is not allowed to install unknown apps from this source"*:
   tap **Settings**, switch on **Allow from this source**, then go back.
3. Tap **Install** (or **Update** if an older Wildmap is already there).
4. Tap **Open**. Done!

**Never uninstall Wildmap to "fix" an update problem.** Uninstalling deletes all your saves. Updates install over the top.

## Part E — iPhone (IPA) — read this first

- Apple only lets an app onto an iPhone if it is signed with an **Apple Developer account** (paid, about $99 a year).
- Without that, GitHub makes an **unsigned** IPA. It can't be installed as it is. It has to be re-signed with an Apple
  account, for example with a tool like Sideloadly or AltStore on a computer.
- To get a ready-to-install signed IPA, add these extra secrets (same way as Part A2). They come from your Apple
  Developer account:
  - `APPLE_TEAM_ID`: your Apple Team ID (10 letters/numbers, shown in the Apple Developer website under Membership).
  - `IOS_CERT_P12_BASE64`: your Apple distribution certificate (`.p12` file), turned into base64 like in A1.
  - `IOS_CERT_PASSWORD`: the password of that `.p12` file.
  - `IOS_PROFILE_BASE64`: your provisioning profile (`.mobileprovision` file), turned into base64 like in A1.
- After that, choosing `all` or `ios` gives a signed `Wildmap-0.13.0.ipa`.

## If something goes wrong (red cross ✗)

1. Click the run with the red cross, then click the red job (e.g. **android**), then the red step. Read the message.
2. Common messages:
   - **"Add the WILDMAP_KEYSTORE_BASE64 and WILDMAP_KEYSTORE_PASSWORD secrets first"**: do Part A again and check
     the names are typed **exactly** right, in capital letters.
   - **"Keystore was tampered with, or password was incorrect"**: the password secret is wrong. Make it again in
     Part A2 (open it, click **Update secret**, paste the right password).
   - **Base64 or "invalid input"** errors: the long text was cut or has spaces in it. Copy it again, all of it.
   - **The phone says "App not installed" when updating**: the version number wasn't bigger than the old one, or the
     game was signed with a different keystore. Build again with a bigger version.
3. Still stuck? Copy the red message into the Wildmap chat with Claude.

---

# Way 2 — Build the APK on your own computer

You need a Windows, Mac or Linux computer, about 10 GB of free space and an internet connection. This makes the APK only.

## Step 1 — Install the tools (one time)

1. **Java 17:** go to https://adoptium.net, download **Temurin 17 (LTS)** for your computer and install it
   (Next, Next, Finish).
2. **Android Studio:** go to https://developer.android.com/studio, download and install it. Open it once and let it
   finish its "Setup Wizard". Choose **Standard**, then keep clicking Next until it downloads the Android SDK.
   - When it finishes, go to **Settings → Languages & Frameworks → Android SDK** and write down the
     **Android SDK Location** shown at the top. You need it later.
   - On the **SDK Tools** tab there, tick **Android SDK Build-Tools**, **Android SDK Command-line Tools** and
     **Android SDK Platform-Tools**, then click **Apply**.
3. **Godot 4.5.1:** go to https://godotengine.org/download/archive/, find **4.5.1-stable** and download the normal
   **Godot Engine** (not ".NET"). Unzip it somewhere easy, such as a folder `Godot` on your Desktop.
   It doesn't need installing. Just double-click the Godot program to open it.
4. **The project files:** open the repo on GitHub, click the green **Code** button, then **Download ZIP**. Unzip it.
   You get a folder `wildmap-main`.

## Step 2 — Set up Godot (one time)

1. Open Godot. In the Project Manager, click **Import**. Choose the `project.godot` file inside `wildmap-main`, then click
   **Import & Edit**. The first opening takes a minute.
2. Top menu: **Editor → Manage Export Templates…** Click **Download and Install**. Wait until it says installed,
   then close the window.
3. Top menu: **Editor → Editor Settings…** In the search box, type `android`. Under **Export → Android**:
   - **Java SDK Path**: the folder where Java 17 was installed.
     - Windows: usually `C:\Program Files\Eclipse Adoptium\jdk-17…`
     - Mac: `/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home`
   - **Android SDK Path**: the Android SDK Location you wrote down in Step 1.
   - Close the settings window.

## Step 3 — Build the APK (every time)

1. Put `wildmap.keystore` somewhere safe on your computer, for example in a `Keys` folder in your Documents.
   **Not inside the project folder.**
2. Top menu: **Project → Export…** On the left, click **Android**.
3. On the right, find the **Keystore** section, under **Release**:
   - **Release:** click the folder icon and choose your `wildmap.keystore`.
   - **Release User:** `wildmap`
   - **Release Password:** the keystore password.
4. Find **Version**:
   - **Code:** make it bigger than the last version. The rule: version 0.13.0 → `1300`, 0.14.0 → `1400`,
     1.0.0 → `10000`.
   - **Name:** for example `0.13.0`.
5. **First, pre-build the island** (makes the game smoother; skip it and the game still works, just slower):
   open a terminal in the project folder and run `godot --headless --path . -- --no-bake --tscript=bake_world`.
   Wait about 2 minutes until it prints `BAKED`. (GitHub does this step for you automatically.)
6. At the bottom, click **Export Project…**. Choose where to save it, name it `Wildmap.apk`, **untick**
   "Export With Debug", and click **Save**.
7. Wait about a minute. Your `Wildmap.apk` is ready. Copy it to the phone and install it like in Part D.

**Nearby rooms (Bluetooth play):** the APK from steps 1–7 has Wi-Fi rooms only. To include nearby rooms, before
step 6 tick **Gradle Build → Use Gradle Build** in the Android export settings, and once use **Project → Install
Android Build Template…**. The export then takes a few minutes longer (it downloads Google's Nearby library the
first time). The GitHub build (Way 1) always includes nearby rooms.

**About the password:** Godot keeps the keystore password in a hidden file, `.godot/export_credentials.cfg`, inside
the project folder, and never in `export_presets.cfg`. The `.godot` folder is never uploaded to the repo (it's in
`.gitignore`). Don't zip and share your whole project folder with anyone, because it contains that hidden file.

---

## Keep these safe, for ever

- `wildmap.keystore` and its password: keep a copy in at least two private places (e.g. Google Drive and a USB stick).
  If they're lost, nobody can ever make an update that installs over the old game.
- Never upload the keystore or the password into the repo.

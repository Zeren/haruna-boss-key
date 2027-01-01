# Haruna Boss Key Patch

A minimal, native **Boss Key** (panic button) patch for the [KDE Haruna](https://github.com/KDE/haruna) video player — inspired by Media Player Classic (MPC-HC / MPC-BE).

Pressing a single key (`B` by default, configurable in Haruna's settings) immediately **pauses playback** and **minimizes the window** using native Qt/Wayland/X11 window management, without auto-resuming when restored.

> For the full technical design, invariants, and edge-case handling, see [`SPEC.md`](SPEC.md).

---

## Features

- **Native Qt/QML action (`bossKeyAction`):** No fragile shell/D-Bus/custom-`mpv` workarounds.
- **Instant Pause + Minimize:** Pauses `libmpv` immediately and minimizes the window (`showMinimized()`), working cleanly on both **Wayland (KDE Plasma 6)** and **X11**, including from **fullscreen**.
- **Safe with "Pause while minimized":** Explicitly marks pre-minimize state as paused so restoring the window from the taskbar never accidentally resumes playback.
- **Full UI integration:**
  - Appears in **Settings → Keyboard Shortcuts** (default shortcut: `B`).
  - Appears in **Settings → Mouse** and **Open Actions Dialog** (`Ctrl+\``).
  - Available in the **Playback** menu.
- **Clean `/usr/local` install:** Keeps your distribution's `/usr/bin/haruna` package untouched while taking precedence in `$PATH`.

---

## Target Upstream Version

- **Upstream:** [`KDE/haruna`](https://github.com/KDE/haruna)
- **Tag:** `v1.9.1`

---

## Prerequisites

Haruna `v1.9.1` requires **Qt >= 6.9.0** and **KDE Frameworks >= 6.24.0**.

### Ubuntu 26.04 LTS (`resolute`) / Debian-based distros

```bash
sudo apt update
sudo apt install -y \
  build-essential cmake ninja-build git pkg-config gettext \
  extra-cmake-modules \
  qt6-base-dev qt6-5compat-dev qt6-declarative-dev qt6-shadertools-dev \
  libkirigami-dev \
  libkf6breezeicons-dev libkf6colorscheme-dev libkf6config-dev \
  libkf6coreaddons-dev libkf6crash-dev libkf6filemetadata-dev \
  libkf6i18n-dev libkf6iconthemes-dev libkf6kio-dev libkf6windowsystem-dev \
  libmpvqt-dev libkdsingleapplication-qt6-dev \
  libavcodec-dev libavformat-dev libavutil-dev libswscale-dev
```

### Other Linux Distributions

Install the development packages for:
- CMake, Ninja, C++ compiler, Extra CMake Modules (ECM >= 6.24)
- Qt6 (`Core`, `Core5Compat`, `Gui`, `Qml`, `Quick`, `QuickControls2`, `Sql`, `ShaderTools`, `DBus`)
- KDE Frameworks 6 (`ColorScheme`, `Config`, `CoreAddons`, `Crash`, `FileMetaData`, `I18n`, `IconThemes`, `KIO`, `Kirigami`, `WindowSystem`, `Breeze`)
- `MpvQt`, `KDSingleApplication-qt6`, `FFmpeg` (`avcodec`, `avformat`, `avutil`, `swscale`)

---

## Build & Install

Clone this repository and run the build script:

```bash
./scripts/build-and-install.sh
```

What this script does:
1. Clones `KDE/haruna` at tag `v1.9.1` into `upstream/haruna/` (gitignored).
2. Verifies and applies all patches from `patches/` (the Boss Key feature patch + a small KF6 `6.24.0` compatibility guard for `KAboutData::setUrl`).
3. Builds Haruna in `Release` mode inside `build/` (gitignored).
4. Installs to `/usr/local` (`/usr/local/bin/haruna`).

### Build Options

```bash
# Compile only (without installing to /usr/local)
./scripts/build-and-install.sh --build-only

# Install to a custom prefix (e.g., user-local without sudo)
./scripts/build-and-install.sh --prefix "$HOME/.local"

# Try building against a different upstream tag
./scripts/build-and-install.sh --tag v1.9.1
```

### Verify Installation

```bash
which haruna          # Should print /usr/local/bin/haruna
haruna --version      # Should print haruna 1.9.1
```

---

## Usage & Shortcut Configuration

- Press **`B`** during playback to pause and minimize Haruna immediately.
- To change the shortcut, open **Settings → Keyboard Shortcuts** and search for **Boss Key**.
- If you previously bound `B` to a custom command in `~/.config/haruna/shortcuts.conf`, clear or delete that old custom command binding so it does not conflict with the native **Boss Key** action.

---

## Uninstall

To cleanly remove every file installed to `/usr/local`:

```bash
./scripts/uninstall.sh
```

---

## Updating / Rebasing the Patch for Newer Haruna Versions

```bash
cd upstream/haruna
git fetch origin --tags
git checkout -b boss-key-<new-tag> <new-tag>
git am ../../patches/0001-Add-Boss-Key-action.patch
# Resolve any conflicts if needed, then regenerate the patch:
git format-patch -1 -o ../../patches/
```

---

## Repository Layout

```text
.
├── LICENSE                              # GPL-3.0-or-later
├── README.md                            # This file
├── SPEC.md                              # Engineering specification (source of truth)
├── patches/
│   ├── 0001-Add-Boss-Key-action.patch                 # Boss Key patch against KDE/haruna v1.9.1
│   └── 0002-Guard-KAboutData-setUrl-for-KF6-6.24.patch # Guard KAboutData::setUrl for KF6 6.24.0
└── scripts/
    ├── build-and-install.sh             # Fetch, patch, build, and install
    └── uninstall.sh                     # Cleanly uninstall using install_manifest.txt
```

---

## License

This project and its patches are licensed under **GPL-3.0-or-later**, matching upstream [KDE Haruna](https://github.com/KDE/haruna). See [`LICENSE`](LICENSE).

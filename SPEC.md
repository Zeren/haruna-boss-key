# Specification: Haruna Boss Key Patch

This document is the source of truth for the `haruna-boss-key` project. It defines the desired behavior, architecture, target version, packaging/installation strategy, and verification criteria.

---

## 1. Motivation & Goal

[Haruna](https://github.com/KDE/haruna) is a Qt6/QML video player built on top of `libmpv` and KDE Frameworks 6. Unlike Media Player Classic (MPC-HC / MPC-BE), Haruna does not provide a native **Boss Key** (panic button) action that immediately pauses playback and minimizes the window with a single keystroke.

Workarounds using Haruna's custom `mpv` commands (`run qdbus ...`) are fragile across desktop environments, Wayland compositors, and Qt5/Qt6 (`qdbus` vs. `qdbus6`) transitions.

**Goal:** Maintain a minimal, clean, upstream-compatible Git patch that adds a first-class native **Boss Key** action to Haruna, along with reproducible scripts to build and install the patched Haruna into `/usr/local`.

---

## 2. Target Environment & Upstream Version

| Item | Specification |
| --- | --- |
| Upstream repository | `https://github.com/KDE/haruna` |
| Target upstream tag | `v1.9.1` |
| Primary desktop environment | KDE Plasma 6 on Wayland (also compatible with X11) |
| Primary OS reference | Ubuntu 26.04 LTS (`resolute`, Qt 6.10+, KF6 6.24+) |
| Installation prefix | `/usr/local` (`/usr/local/bin/haruna`) |
| License | GPL-3.0-or-later (matching upstream Haruna) |

---

## 3. Functional Specification

### 3.1 Action Definition

A new built-in action is added to Haruna's `ActionsModel`:

- **Action ID (`name`):** `bossKeyAction`
- **Display label (`text`):** `Boss Key` (translatable via `i18nc("@action", "Boss Key")`)
- **Description:** `Pause playback and minimize the window`
- **Icon:** `window-minimize` (standard Breeze / FreeDesktop icon)
- **Default shortcut:** `B` (`Qt::Key_B`, unused in upstream Haruna `v1.9.1`)
- **Type:** `NormalAction`

Because the action is registered in `ActionsModel`, it automatically integrates with:
- **Settings → Keyboard Shortcuts** (customizable shortcut, persisted to `~/.config/haruna/shortcuts.conf`, with standard conflict detection)
- **Settings → Mouse** (can be bound to any mouse button/modifier)
- **Open Actions Dialog** (`Ctrl+\``)
- **Playback Menu** (`PlaybackMenu.qml` and `GlobalPlaybackMenu.qml`)

### 3.2 Runtime Behavior

When `bossKeyAction` is triggered:

1. **Pause playback immediately:** Sets `mpv.pause = true` (non-blocking `libmpv` property update so audio and video stop immediately without stalling the UI thread).
2. **Minimize the main window:** Calls `appWindow.showMinimized()`, which maps to native window minimization (`xdg_toplevel_set_minimized` on Wayland, standard minimize on X11).
3. **Never auto-resume on restore:** Even if the user has Haruna's **Pause while minimized** setting (`PlaybackSettings.pauseWhileMinimized`) enabled, restoring the window after a Boss Key press **must keep playback paused**.

### 3.3 Edge Cases & Invariants

| Scenario | Required Behavior |
| --- | --- |
| Video is playing (windowed or maximized) | Pauses playback and minimizes window. Restoring the window keeps playback paused. |
| Video is playing in **Fullscreen** | Pauses playback and minimizes window directly. Restoring the window keeps playback paused. |
| Video is already paused | Remains paused (`mpv.pause = true` is idempotent) and minimizes window. |
| No media loaded | Safely minimizes window without errors. |
| `PlaybackSettings.pauseWhileMinimized` is enabled | Because `mpv.pause = true` updates `MpvItem::m_pause` asynchronously via `libmpv`, `onVisibilityChanged(Window.Minimized)` could observe stale `mpv.pause === false` and record `preMinimizePlaybackState = Playing`. To prevent auto-resume on unminimize, `Main.qml` tracks a `bossKeyTriggered` guard flag and explicitly sets `mpv.preMinimizePlaybackState = MpvVideo.PlaybackState.Paused` before minimizing. |
| Existing user shortcut conflict | If the user previously mapped `B` to another action or custom command in `shortcuts.conf`, Haruna's `ActionsModel::getShortcut` honors saved configuration; users can adjust/remove old bindings in Settings → Keyboard Shortcuts. |

### 3.4 Non-Goals (Out of Scope for v1)

- Hiding completely to a system tray icon (`QSystemTrayIcon` / `KStatusNotifierItem`).
- Global system-wide shortcut while Haruna is unfocused (the Boss Key acts as a Haruna window shortcut, matching MPC's default behavior).
- Modifying or clearing MPRIS2 metadata.
- Replacing the distro package manager's `/usr/bin/haruna` directly (the patched build installs cleanly into `/usr/local`, which takes precedence in `$PATH` and does not conflict with `apt`).

---

## 4. Technical Design (Patch Scope)

The repository maintains two clean, focused patches against upstream `v1.9.1`:

### 4.1 Feature Patch (`patches/0001-Add-Boss-Key-action.patch`)

Modifies only the minimal set of upstream files:

1. `src/models/actionsmodel.h`
   - Declare `void bossKeyAction();` in `Q_SIGNALS`.
2. `src/models/actionsmodel.cpp`
   - Register `bossKeyAction` in `ActionsModel::ActionsModel` with label `"Boss Key"`, icon `"window-minimize"`, default shortcut `Qt::Key_B`, and description `"Pause playback and minimize the window"`.
3. `src/qml/Actions.qml`
   - Handle `function onBossKeyAction()` in `Connections { target: Models.actionsModel }`, calling `mainWindow.bossKey()`.
4. `src/qml/Main.qml`
   - Add `property bool bossKeyTriggered: false`.
   - Add `function bossKey() : void` that sets `bossKeyTriggered = true`, `mpv.preMinimizePlaybackState = MpvVideo.PlaybackState.Paused`, `mpv.pause = true`, and calls `appWindow.showMinimized()`.
   - Update `onVisibilityChanged` so that if `bossKeyTriggered` is set when `Window.Minimized` arrives, `preMinimizePlaybackState` is forced to `Paused`, and reset `bossKeyTriggered = false`.
5. `src/qml/Menus/PlaybackMenu.qml` & `src/qml/Menus/Global/GlobalPlaybackMenu.qml`
   - Add a menu entry for `HarunaApp.actions.bossKeyAction`.

### 4.2 KF6 6.24 Compatibility Patch (`patches/0002-Guard-KAboutData-setUrl-for-KF6-6.24.patch`)

Upstream `v1.9.1` declares `KF6_MIN_VERSION 6.24.0` in `CMakeLists.txt`, yet calls `KAboutData::setUrl(KAboutData::Donation, ...)` in `src/application.cpp`, which was introduced in KCoreAddons `6.25.0`. This patch guards that single call with `#if KCOREADDONS_VERSION >= QT_VERSION_CHECK(6, 25, 0)` so `v1.9.1` compiles cleanly on both KF6 `6.24.0` (e.g., Ubuntu 26.04 LTS) and `6.25.0+`.

---

## 5. Repository Structure & Workflow

```text
haruna-boss-key/
├── .gitignore
├── LICENSE                              # GPL-3.0-or-later
├── README.md                            # User guide, build & install instructions
├── SPEC.md                              # This specification (source of truth)
├── patches/
│   ├── 0001-Add-Boss-Key-action.patch                 # Boss Key feature patch against v1.9.1
│   └── 0002-Guard-KAboutData-setUrl-for-KF6-6.24.patch # KF6 6.24.0 compatibility guard
└── scripts/
    ├── build-and-install.sh             # Clones v1.9.1, applies patch, builds, installs to /usr/local
    └── uninstall.sh                     # Removes installed files using build/install_manifest.txt
```

- `upstream/` and `build/` are local working directories and must remain gitignored.
- Patches are maintained via `git format-patch` so they can be cleanly applied with `git am` / `git apply` or rebased onto future Haruna releases.

---

## 6. Build & Installation Specification

- **Build system:** System CMake (`/usr/bin/cmake` preferred when available) + Ninja (falls back to Unix Makefiles if `ninja` is absent).
- **Build type:** `Release`.
- **Install prefix:** `/usr/local` (`-DCMAKE_INSTALL_PREFIX=/usr/local`).
- **Desktop integration:** Installs `/usr/local/bin/haruna` and desktop/icon assets under `/usr/local/share/...`. Because `/usr/local/bin` precedes `/usr/bin` in standard `$PATH`, running `haruna` launches the patched `v1.9.1` build without touching the system package.
- **Uninstallation:** Uses CMake's generated `build/install_manifest.txt` via `scripts/uninstall.sh` to remove every installed file cleanly.

---

## 7. Verification Criteria

The implementation is considered complete when:

1. `patches/0001-Add-Boss-Key-action.patch` applies cleanly (`git apply --check`) onto a fresh checkout of `KDE/haruna` tag `v1.9.1`.
2. CMake configuration and compilation succeed with zero errors.
3. `/usr/local/bin/haruna --version` reports `haruna 1.9.1`.
4. **Boss Key** appears in *Settings → Keyboard Shortcuts* (default `B`) and in the *Playback* menu.
5. Pressing `B` while playing a video (both windowed and fullscreen) immediately pauses playback and minimizes the window.
6. Restoring Haruna from the taskbar keeps the video paused — both with *Pause while minimized* disabled and enabled.

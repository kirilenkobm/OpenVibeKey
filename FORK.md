# Installing this fork on another Mac

This personal fork adds **Scroll Up** and **Scroll Down** to the key menus. The upstream pull request contains the scroll change; this installer is maintained separately in the fork.

You need macOS 13 or later, Git, and an Apple developer toolchain with **Swift 6 or later**. Xcode 16 or newer, or compatible Command Line Tools, supplies the toolchain. Check it with `swift --version`.

Quit Open VibeKey from its menu bar icon before installing. Then run:

```sh
git clone https://github.com/kirilenkobm/OpenVibeKey.git
cd OpenVibeKey
bash scripts/install-local.sh
```

The script builds the checked-out source, locally signs the application, installs it as `/Applications/Open VibeKey.app`, and opens it. It keeps existing profiles and saves any replaced app under `dist/backups/`. Installation requires write access to `/Applications`.

To update this checkout later:

```sh
git pull --ff-only
bash scripts/install-local.sh
```

To build an app under `dist/` without installing or opening it:

```sh
bash scripts/install-local.sh --build-only
```

This is a local source installation, so Homebrew does not manage or update it. The upstream `brew install --cask palaemonboy/tap/openvibekey` command installs the upstream release.

Local signing differs from the official release. macOS may require you to grant Accessibility access again after replacing the app. If its old entry is enabled but access is still denied, remove that entry from **System Settings → Privacy & Security → Accessibility**, then add `/Applications/Open VibeKey.app` again and enable it. Complete any password or Touch ID prompt yourself. Microphone and notification permissions are checked by the app as well.

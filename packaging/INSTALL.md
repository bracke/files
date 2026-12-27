# Installing Files

Each release offers installers as well as plain archives:

- **Linux:** `files-VERSION-linux-x86_64.deb` (Debian, Ubuntu) or `.rpm`
  (Fedora, openSUSE). Install it with your package manager, e.g.
  `sudo apt install ./files-VERSION-linux-x86_64.deb`; it pulls in GLFW and
  the Vulkan loader, puts the program in `/opt/files` with `files` on your
  PATH, and adds it to the applications menu with its icon.
- **Windows:** `files-VERSION-windows-x86_64-setup.exe` installs it, for you
  alone or for everyone, with a Start menu entry and an uninstaller.
- **macOS:** `files-VERSION-macos-arm64.dmg` (Apple silicon) or
  `macos-x86_64.dmg` (Intel). Drag Files to Applications. It carries every
  library it needs, so Homebrew is not required.

None of them is signed by a paid certificate, so Windows and macOS ask once
before running a downloaded copy: on Windows choose "More info", then "Run
anyway"; on macOS open it, then choose "Open Anyway" under System Settings,
Privacy & Security.

The rest of this file is about the plain archive, which this file comes in.
It holds a ready-built Files:

- `bin/files` (`bin\files.exe` on Windows): the program.
- `bin/files-watch`: a small helper `files` starts for each window, to hear
  when the folder shown changes. Keep it beside `bin/files`; without it
  `files` does this itself, and takes more memory.
- `share/`: its message catalogues, locale data, icons, desktop entry and
  documentation. Keep it next to `bin/`: the program looks for `share/` one
  level above its own folder.

Unpack the archive anywhere, for example `~/.local/opt/files` or
`C:\Program Files\Files`, and start `bin/files`, optionally with a folder to
open. Run `bin/files --help` for the options.

Files draws with Vulkan, so it needs a Vulkan driver for your graphics card,
and it uses the system's own fonts (set `FILES_FONT_PATH` to a `.ttf` or
`.otf` file to choose another). Every other library it needs is listed below
for each system.

## Linux (x86_64)

Built on Ubuntu 24.04, so it needs glibc 2.39 or newer. Install GLFW, the
Vulkan loader and a font:

- Debian, Ubuntu: `sudo apt install libglfw3 libvulkan1 mesa-vulkan-drivers fonts-dejavu-core`
- Fedora: `sudo dnf install glfw vulkan-loader mesa-vulkan-drivers dejavu-sans-fonts`
- Arch: `sudo pacman -S glfw vulkan-icd-loader ttf-dejavu` plus your card's Vulkan driver

`fonts-noto-color-emoji` (or your distribution's Noto Color Emoji) adds colour
emoji. To list Files in your desktop's menu, copy
`share/applications/files.desktop` to `~/.local/share/applications/` and set
its `Exec=` line to the full path of `bin/files`.

## Windows (x86_64)

GLFW and the other DLLs it needs are in `bin\`. The Vulkan loader
(`vulkan-1.dll`) comes with the graphics driver from AMD, Intel or NVIDIA;
update the driver if Files reports that Vulkan is missing.

## macOS (Apple silicon or Intel)

Install the libraries from Homebrew: `brew install glfw vulkan-loader molten-vk`.
The program is not signed by an Apple developer ID, so macOS blocks a
downloaded copy. Clear the quarantine flag once, in the unpacked folder:

    xattr -dr com.apple.quarantine .

The Apple silicon build needs Homebrew in `/opt/homebrew`, the Intel build in
`/usr/local`: their default places.

## When something goes wrong

Started from a menu, Files has no terminal to report to. What goes wrong --
a folder that could not be opened at start, a window that stopped drawing,
an operation that could not be recovered, a crash -- is written to a log
file, made only when there is something in it:

- Linux: `~/.local/state/files/files.log` (under `$XDG_STATE_HOME` when that
  is set)
- macOS: `~/Library/Logs/files/files.log`, also listed in Console.app
- Windows: `%LOCALAPPDATA%\files\files.log`

Past 1 MiB it is moved aside to `files.old.log`. Setting `FILES_DIAGNOSTICS`
still adds the developer trace on standard error.

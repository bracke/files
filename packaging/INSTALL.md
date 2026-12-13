# Installing Files

This archive holds a ready-built Files:

- `bin/files` (`bin\files.exe` on Windows): the program.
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

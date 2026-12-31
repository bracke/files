# files

A desktop file manager written in Ada 2022, rendered with Vulkan and GLFW.

## Download

Ready-built packages for Linux (x86_64), Windows (x86_64) and macOS (Apple
silicon and Intel) are attached to each
[GitHub release](https://github.com/bracke/files/releases), and every CI run on
`main` leaves them as downloadable artifacts of that run:

- a `.deb` and an `.rpm` for Linux, which install to `/opt/files`, add Files to
  the applications menu and pull in GLFW and the Vulkan loader;
- a setup program for Windows (`-setup.exe`), with a Start menu entry and an
  uninstaller;
- a `.dmg` for macOS holding `Files.app`, which carries GLFW, the Vulkan loader
  and MoltenVK, so it needs nothing from Homebrew;
- a plain archive for each (`.tar.gz`, or `.zip` on Windows) holding
  `bin/files`, its `share/` data and `INSTALL.md`, which lists the libraries
  each system needs (GLFW, a Vulkan driver and a font).

None is signed by a paid certificate, so Windows SmartScreen and macOS
Gatekeeper ask once before a downloaded copy runs; `INSTALL.md` says how to let
it. `tools/package_installers` builds the installers (on project_tools'
`Project_Tools.Packaging`); `packaging/windows/files.iss` is the Inno Setup
script. The tag the `/release` workflow
pushes (see "Releasing") is what publishes a release.

## Quick start

On Debian/Ubuntu (Linux; see below for macOS/Windows deps):

```sh
# 1. Sibling crates must sit next to this repo (see "Sibling crate dependencies")
#    See the complete sibling list below, including a11ykit (crate name a11y).
# 2. System libraries
sudo apt-get install -y libvulkan-dev \
  libgtk-3-dev libssl-dev fonts-dejavu-core fonts-noto-color-emoji
# 3. Build and run (Alire provides the GNAT 15 toolchain)
alr build
bin/files [PATH ...]        # defaults to the folders last open
```

Once open: type in the path bar to navigate, double-click or Enter to open,
right-click for the context menu, and press the command palette shortcut to
search commands. Common actions — new file/folder, copy/cut/paste, rename,
duplicate, delete-to-trash (with Undo), compress/extract, open-with — are on the
right-click menu; sorting, view mode, hidden-file visibility, and the theme are
on the bottom bar and in the settings pane.

## Platform status

Long transfers, duplicate, compress/extract, and recursive searches run in helper
processes so the window keeps rendering. Escape or Cancel stops the operation;
completed creations are kept and can be undone. Closing a window stops its helper
without waiting for filesystem I/O. Copies and archives are staged privately and
published only when complete, preserving any destination created concurrently.

Directory refreshes and file watching also run in helpers. The current listing
stays usable while a refresh is pending, and results apply only to the view
that requested them. Paste completion and cancellation do not wait for a reload.

Replace keeps the overwritten item available for rollback and Undo. On native
trash backends this uses an adjacent private `.files-recovery-*` directory. An
ownership record binds the directory identity, original pathname, and `payload`;
an application-data index makes retained payloads discoverable after restart. A
failed rollback leaves that payload in place and records a recovery Undo action.
If the original name is occupied, preserve the occupying item elsewhere and
retry Undo. After a crash, use `files --list-recoveries` to list the global
index, `files --list-recoveries DIRECTORY` to scan one directory, or
`files --recover PAYLOAD` / `files --discard-recovery PAYLOAD` to resolve it.

Linux, Windows, and macOS are all supported targets. Linux is the validated
platform today; the Windows and macOS adapters live in the `hostkit` sibling
and are exercised by the
cross-platform CI matrix (`.github/workflows/ci.yml`), but have not yet been
fully runtime-validated on those operating systems.

## Building

The project is built with [Alire](https://alire.ada.dev/) (`alr`) and must use
Alire GNAT 15. The development, release, tests, and tools manifests
pin `gnat_native = "=15.2.1"`. Confirm with:

```sh
alr exec -- gnatls --version
```

Do not run plain system `gnat*`, `gnatmake`, `gnatls`, `gnatprove`, or
`gprbuild` in this workspace. Use `alr exec -- ...` for compiler and builder
commands so PATH cannot select a different GNAT installation.

### Sibling crate dependencies

`alire.toml` pins runtime crates by **local path**, so they must be checked out as
siblings next to this repository:

```
<parent>/
  files/          ← this repository
  project_tools/
  hostkit/
  humanize/
  messages/
  i18n/
  textrender/
  zlib/
  cryptolib/
  shaping/
  guikit/
  a11ykit/        ← Alire crate name: a11y
```

Clone each pinned crate next to `files/` before building. `project_tools` is
needed by tests and repository checks. The i18n regeneration tools also need
the `httpclient`, `ssllib`, `truststores`, `tarlib`, `awklib`, and `regexp`
siblings, as checked out by CI.

### System libraries (Linux)

The application links Vulkan, and needs a TrueType font for text rendering.
Images are decoded in Ada by the sibling crate imagelib, with no C library.
On Debian/Ubuntu:

```sh
sudo apt-get install -y \
  libvulkan-dev \
  libgtk-3-dev \
  libssl-dev \
  fonts-dejavu-core \
  fonts-noto-color-emoji
```

### System libraries (macOS)

Vulkan on macOS is provided by MoltenVK. With [Homebrew](https://brew.sh/):

```sh
brew install vulkan-headers vulkan-loader molten-vk glfw openssl@3
```

System fonts under `/System/Library/Fonts` are used for text rendering; set
`FILES_FONT_PATH` to override the chosen font.

### System libraries (Windows)

Use the preinstalled MSYS2 shell on GitHub runners, or install
[MSYS2](https://www.msys2.org/) locally, then install libraries for the same
MinGW-w64 ABI used by Alire GNAT:

```sh
pacman -S --needed mingw-w64-x86_64-vulkan-loader \
  mingw-w64-ucrt-x86_64-glfw mingw-w64-x86_64-openssl
```

MSYS2 has dropped glfw from MINGW64, so it alone comes from UCRT64 (it links
through its DLL import library). Set `CPATH` to `C:/msys64/mingw64/include`,
`LIBRARY_PATH` to `C:/msys64/mingw64/lib;C:/msys64/ucrt64/lib`, and add
`C:\msys64\mingw64\bin` and then `C:\msys64\ucrt64\bin` to `PATH`, MINGW64's
ahead of UCRT64's. The LunarG
SDK's MSVC `.lib` files are not compatible with GNAT's MinGW linker. Fonts
in the system's Fonts folder (wherever Windows is installed) and in the
per-user `%LOCALAPPDATA%\Microsoft\Windows\Fonts` are used for text
rendering; set `FILES_FONT_PATH` to override. Noto Color Emoji
(`NotoColorEmoji.ttf`) in either folder is used for emoji ahead of Segoe UI
Emoji.

### Build and run

```sh
alr build
bin/files [PATH ...]      # opens at PATH, or by default the folders last open (at first your home directory)
```

Files defaults to `enhanced`, which fits strokes to pixels at small sizes.
Set `FILES_TEXT_RENDERING=classic` before launch for the original rasterizer
or `FILES_TEXT_RENDERING=dark` for enhanced fitting with coverage gamma 0.75
for light text on a dark background. The selected mode applies to every
theme until restart. All three modes use Textrender's Ada rasterizer.

Runtime smoke checks are available via `bin/files --runtime-smoke` and
`--live-smoke`. `--runtime-smoke` is fully headless (it builds frames, rasterizes
glyphs, and reports counts without a window or GPU).

`--live-smoke` exercises the **full GLFW + Vulkan render path**: it opens a
window, presents real frames, reads the framebuffer back, and structurally
analyses it (that it is not blank, the background does not fill the frame, there
is meaningful drawn "ink", and each of the top/middle/bottom bands has content).
This gate covers the display layer that the headless AUnit suite cannot reach.
It reports a canonical verdict line and exit code:

- `live-smoke: PASS` — exit `0`
- `live-smoke: FAIL <reason>` — exit `1` (a degenerate frame; fails CI)
- `live-smoke: SKIP <reason>` — exit `77` (no display or no Vulkan device)

It runs headlessly against the Mesa **lavapipe** software Vulkan driver under a
virtual display:

```sh
sudo apt-get install -y mesa-vulkan-drivers xvfb
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json \
  xvfb-run -a bin/files --live-smoke
```

CI provisions both dependencies and therefore requires `PASS`; a `SKIP` fails
the Linux job rather than hiding a broken runner configuration.

## Tests

The AUnit suite lives in `tests/` (its own Alire crate):

```sh
cd tests
alr build
./bin/tests
```

The test runner pins `LC_ALL=C` so results are deterministic regardless of the
machine's locale.

For manual thumbnail and Quick Look tests, run `bin/files tests/testfiles`
from the repository root. The [sample checklist](tests/testfiles/README.md)
describes what to expect for each format and how to regenerate the samples.

## Code style

Style is enforced at compile time (see `config/files_config.gpr`): 3-space
indentation, a hard 120-column line limit, full GNAT style checks and warnings,
UTF-8 source encoding, and Ada 2022.

## Documentation

- [`share/doc/files/quick-start.md`](share/doc/files/quick-start.md)
- [`share/doc/files/settings-format.md`](share/doc/files/settings-format.md)
- [`share/doc/files/platform-support.md`](share/doc/files/platform-support.md)
- [`share/doc/files/release-notes.md`](share/doc/files/release-notes.md)

## Releasing

The crate uses two Alire manifests:

- `alire.toml` — the **development** manifest, with local-path pins to the
  runtime sibling crates: `hostkit`, `humanize`, `messages`, `i18n`,
  `textrender`, `zlib`, `cryptolib`, `shaping`, `guikit` and `a11y` (checked out as
  `../a11ykit`), as laid out under "Sibling crate dependencies".
- `alire.release.toml` — the **publishable** manifest: identical metadata but
  **no local pins** (it depends on published crates through explicit compatible
  or exact version constraints).

Their versions and dependency sets are kept in sync by the release-readiness
checker, which is built on `project_tools` (`Release_Checks` / `Alire_Manifests`):

```sh
cd tools && alr build && cd ..
tools/bin/release_check
tools/bin/outdated_pins
tools/bin/check_all
```

CI, and the packages it makes, build the sibling crates at the revisions named
in `.github/workflows/ci.yml`. `outdated_pins` lists those that are behind the
newest pushed revision of the branch each sibling checkout follows;
`package_installers linux` prints the same list before it packages.

To cut a release, run the `/release <version>` workflow (e.g. `/release 0.1.0`).
It bumps both manifests, rolls `share/doc/files/release-notes.md` (a
[Keep a Changelog](https://keepachangelog.com/) changelog), runs the full
verification chain plus `release_check`, and tags `v<version>`.

Publishing to the Alire community index additionally requires that the runtime
sibling crates are themselves published (the released `files` depends on them
by version, not by path), and is done from `alire.release.toml`.

## License

Licensed under either of

- MIT ([LICENSE-MIT](LICENSE-MIT)), or
- Apache License, Version 2.0 with the LLVM exception
  ([LICENSE-APACHE](LICENSE-APACHE))

at your option.

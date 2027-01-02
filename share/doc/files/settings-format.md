# Files Settings Format

The settings file is a plain text file with named sections and `key = value`
entries. Missing settings use built-in defaults. A value may be quoted
(`"..."`); quoting keeps a value that contains `=`, starts with `#`, or ends
in a blank intact. Sections are written in the order below; the last five are
written only when they hold something.

## Edits from elsewhere

The file may change while files runs: another files process saves it, or
you edit it by hand. Before each save, files reads the file again; when it
changed since files last read or wrote it, each `[settings]` value files
changed in the meantime keeps files' value and every other one takes the
file's. Lists and mappings merge entry by entry: a favorite, label,
filetype, icon, open action, shortcut or saved search that files added, removed or
changed is applied to the file's, and the file's other entries stay;
recent items files opened in the meantime come first, then the file's. A
file changed into one that is rejected (below) is not saved over, nor is a
merge that would make the file too large to load: files says so and keeps
its changes for the session. The same applies at startup to a settings file that cannot
be looked at: files runs on defaults and saves nothing.

## What rejects the file

The file loads whole or not at all. When it is rejected, files reports why at
startup, runs on built-in defaults, and saves nothing: writing the defaults
back would erase the bookmarks, labels and mappings of a file that is only
unreadable to this build, so it is left for you to fix. A file is rejected
when it holds:

- a section header naming no section above (`[colours]`), or a `key = value`
  line before the first header;
- a line that is neither blank, a `#` comment, a `[section]` header, nor a
  `key = value` entry (no `=`);
- in `[settings]`, a key not listed below, or a value the key does not
  accept (`font_pixel_size = 9`, `theme = blue`, `sort_ascending = yes`);
- in `[filetypes]` or `[icons]`, an empty or malformed key or value; in
  `[open-actions]`, an unknown base or modifier, an empty executable, or a
  placeholder embedded in a larger argument;
- a NUL byte anywhere, a line over 64 KiB, more than 4096 entries, or more
  than 1 MiB in all.

Not everything that looks wrong rejects the file: a label with an unknown
color and a shortcut for an unknown command or with a misspelt combo are
skipped (see their sections), and a repeated bookmark or recent entry loads
once.

## `[settings]`

Global options. Booleans are `true` or `false`, in any case (`TRUE` loads). A key
that is absent takes its default; the keys marked *omitted when default* are
written only after they change.

| Key | Values | Default |
|---|---|---|
| `default_view_mode` | `small_icons` (or `small`), `large_icons` (or `large`), `details` | `small_icons` |
| `show_hidden_files` | boolean | `false` |
| `show_file_extensions` | boolean | `true` |
| `show_used_space` | boolean: the status bar shows used space rather than free space | `false` |
| `show_space_bar` | boolean: a used/free bar instead, taking precedence over `show_used_space` | `false` |
| `show_item_totals` | boolean: the size of everything listed instead, and each folder's full size in the small icons and details views; takes precedence over both | `false` |
| `sort_field` | `name`, `filetype`, `size`, `created`, `modified`, `kind`, `length`, `artist`, `dimensions`, `taken` | `name` |
| `sort_ascending` | boolean | `true` |
| `theme` | `dark`, `light`, `high_contrast` | `dark` |
| `syntax_theme` | `same`, `solarized_dark`, `solarized_light`, `monokai`, `github_dark`, `github_light`: the colours of the text Quick Look shows; *omitted when default* | `same` |
| `icon_theme` | `"files-basic"`, `"files-high-contrast"` (quoted) | `"files-basic"` |
| `font_pixel_size` | whole number, 10 to 32 | `16` |
| `info_pane_open` | boolean: the info pane is open at start | `false` |
| `use_system_default_opener` | boolean: without a matching open action, use the host's default opener | `true` |
| `check_copies` | boolean: each file pasted or dropped is read back from the disk it was copied to and compared | `false` |
| `group_by` | `none`, `type`, `modified`, `size`, `label` | `none` |
| `detail_column_order` | comma-separated permutation of `name`, `modified`, `size`, `filetype` (or `type`), `created`, `permissions`, `dimensions`, `length`, `artist`, `taken`, `name` first (the last four may be missing: they then come last); *omitted when default* | `name,modified,size,filetype,created,permissions,dimensions,length,artist,taken` |
| `detail_column_<column>` | boolean, for `modified`, `size`, `filetype`, `created`, `permissions`, `dimensions`, `length`, `artist`, `taken` | `true` for the first three, `false` for the others |
| `detail_column_width_<column>` | width in reference pixels (scaled with the line height), `0` for the proportional default; *omitted when default* | `0` |
| `trash_days` | whole number of days, 0 to 3650: how long an item stays in the trash before it is deleted for good; `0` for always; Linux only | `0` |
| `window_width`, `window_height` | pixels, clamped to 200 to 16384, `0` for the platform default; *omitted when default* | `0` |

Two invalid values do not reject the file: a `detail_column_width_<column>`
that is not a plain decimal number resets that column to its proportional
default (`0`), and a `window_width` or `window_height` that is not one keeps
the platform default. An invalid `detail_column_order` (a column older than 0.1.2 missing,
repeated or unknown) does reject it; a valid one is read with `name` moved to
the front, wherever it was listed.

Older files may carry `high_contrast_theme` and `light_theme` booleans in place
of `theme`. They still load: when `theme` is absent, `high_contrast_theme =
true` selects `high_contrast`, otherwise `light_theme = true` selects `light`;
a `theme` key, wherever it appears, wins over both. They are never written.

## `[filetypes]`

Maps filename extensions to filetype identifiers, one `extension = filetype`
per line.

An extension this section does not list is classified by the program's own
table of common extensions (`gif`, `csv`, `html`, `mkv`, `7z` and the like),
or is unknown. To give one of those another filetype, list it here.

## `[icons]`

Maps filetype identifiers to icon identifiers, one `filetype = icon` per line.

The icons are `folder`, `link`, `executable`, `text`, `markdown`, `ada`,
`image`, `archive`, `audio`, `video`, `pdf`, `document`, `spreadsheet`,
`code`, `package`, `email`, `presentation`, `settings`, `ebook`, `font`,
`model`, `ai-model`, `html`, `css`, `svg`,
`disk-image`, `database`, `certificate`, `calendar`, `contact`, `subtitles`,
`library`, `drawing` and `unknown`. A filetype this section does not list is drawn with its own
kind's icon. `unknown` yields to that icon too, and `text` yields to
the icons from `archive` to `drawing` in this list, `image` to `svg`: a settings
file written before those existed maps such files to `unknown`, `text` or `image`, and
they are drawn as what they are.

## `[open-actions]`

Maps filetypes, and modifier-specific filetype tokens, to an executable plus
an argument vector.

Open actions are argument vectors, not shell command strings. Shell execution
is used only when the action explicitly opts in (`shell:`).

Supported placeholders:

1. `{path}` expands to the full selected file path.
2. `{parent}` expands to the parent directory.
3. `{name}` expands to the filename with extension.
4. `{stem}` expands to the filename without extension.
5. `{extension}` expands to the extension without the leading dot, as the
   name spells it.

Placeholders must occupy a whole argument. Embedded placeholder interpolation
is rejected before execution.

Modifier-specific open-action tokens normalize modifiers in this order:

1. `shift`
2. `control`
3. `alt`
4. `meta`

For example, `text/plain+control+alt` is checked before falling back to
`text/plain`.

## `[bookmarks]`

The favorites, in the order they were starred, one
`bookmark = "<path>"` per line. A path holding a NUL or a line break cannot
be stored. An older file may write the bare path as the key; it still loads.

## `[labels]`

Color labels, one `label = "<color>|<path>"` per line, where `<color>` is one
of `red`, `orange`, `yellow`, `green`, `blue`, `purple`, `gray`. The path is
everything after the first `|`, so it may itself contain `|` or `=`. An entry
with an unknown color is skipped, so one bad tag never blocks loading.

## `[notes]`

Notes on items, one `note = "<note>|<path>"` per line. In the note a `|` is
written `%7C` and a `%` as `%25`; it is one line of at most 1000 bytes. An
entry whose note cannot be kept is skipped. Versions before notes reject a file
with this section.

## `[recent]`

Recently opened items and folders, most recent first, one
`recent = "<path>"` per line, at most 50 entries.

## `[shortcuts]`

Keyboard-shortcut overrides. Each entry is written as
`shortcut = "<command>|<combo>"`, where `<command>` is a stable command
identifier and `<combo>` is the shortcut text (modifiers then key, joined by
`+`, e.g. `control+shift+1`). An empty `<combo>` records an explicit unbind
that suppresses the command's built-in default. Overrides for unknown command
identifiers are ignored, so a stale file never blocks startup. A combo with a
token files does not know -- a misspelt modifier or key (`control+bogus`,
`control+shfit+1`), an empty token, or more than one key -- is skipped as
well: the command keeps its default binding instead of losing it or taking
whatever the rest of the combo names. Such ignored lines are not kept: the
next save writes the shortcuts as they are in force.

## `[searches]`

Saved searches, in the order they were saved, one
`search = "<name>|<folder>|<words>|<place>|<searched>|<type>|<age>|<size>|<read as>|<sort>|<direction>"`
per line. In the first three a `|` is written `%7C` and a `%` as `%25`. The
others name what is chosen in the search bar; `<searched>` is `names` or
`contents`, `<read as>` is `words` or `pattern`. `<sort>` is named as in
`sort_field`, `<direction>` is `ascending` or `descending`; an entry without
the two leaves the sorting as it is. An entry that lacks a field,
names a choice files does not know or repeats a name is skipped. Versions
before saved searches reject a file with this section.

## `[commands]`

The commands added to an item's menu, in the order they were added, one
`command = "<name>|<line>"` per line, with `|` and `%` in the name written as
above. `<line>` is the program and its arguments, where `%F` stands for the
selected items and `%f` for one of them. An entry without a name or a line, or
that repeats a name, is skipped. Versions before these reject a file with this
section.

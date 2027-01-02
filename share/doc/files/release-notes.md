# Files Release Notes

All notable changes are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/); this project uses
[semantic versioning](https://semver.org/). The `[Unreleased]` section
accumulates changes; `tools/bin/release_check` and the `/release` process move
it under a dated version heading when a release is cut.

## [Unreleased]

### Added

- A copy can be paused and resumed, with Space or its panel's button. Another one
  started meanwhile waits for it, and its panel says how many wait.
- A copy says how much of it is done, how fast it goes and how long it still
  takes, and its bar follows the bytes rather than the files.
- Quick Look plays a folder's songs one after another. The button beside play, or
  S, has it stop after the song instead.
  Two buttons more, or R and H, repeat the folder's songs or one of them, and
  play them in any order.
- A photo's place in the info pane is a link, and Show Place on Map is in its
  menu: both show it on OpenStreetMap in the browser.
- Run Command, in an item's menu, runs a program on the selected items and keeps
  it there as a command of your own; Forget Command takes one out again.
- Note writes a note or tags about the selected items. The info pane shows it, it
  follows a rename, and `note:word` in the filter finds it.
- Slideshow, in the menu of a folder's empty area or with S over a picture in
  Quick Look, shows the folder's pictures one after another on the whole screen.
- The details view has a column for when a photo was taken, off until chosen, and
  the list can be sorted by it.
- Quick Look shows a film's subtitles, its own or those in a file beside it, once
  they are switched on beside the play button.
- Crop Pictures copies a part of each selected picture. Remove Photo Details
  copies photos without their place, time, camera and comments.
- Join PDFs makes one of the selected PDFs, in the order shown.
- Extract Pages from PDF makes a PDF of some pages of another, or splits it into
  one for each page or each part that is typed.
- The info pane shows a photo's camera, lens, exposure and the place it was taken.
- Permissions for Everything Inside changes those of whole folders, with an Undo.
- Encrypt makes a 7z archive that hides the files and their names behind a
  password. Compress with Password makes a Zip, whose names can be read.
- Items can leave the trash by themselves after a number of days, chosen in the
  settings. They never do unless you choose so; on Linux alone.
- Compare and Sync Folders, in the menu of two selected folders, says how they
  differ all the way down, shows the differences as a text, and copies what one
  lacks or has older from the other, one way or both. Nothing is deleted, and one
  Undo takes it back.
- Edit Song Details, in a music file's menu, changes its title, artist, album,
  genre, year or comment; the sound stays as it is.
- Add to Archive puts the selection into a Zip, 7z or tar archive in the same
  folder. Compress also makes `.tar.gz`, `.tar.xz` and Zip archives that open only
  with a password.
- Resize Pictures, Convert to PNG and Convert to JPEG make copies of the selected
  pictures.
- The list can be sorted by length, artist and dimensions.
- Verify Checksum compares a file with the checksum given for it: MD5, SHA-1,
  SHA-256, SHA-384 or SHA-512.
- Change Date sets when the selected items were last modified.
- Set as Desktop Background, Send by E-mail and Send by Bluetooth, where the
  desktop offers them.
- Overwrite and Delete writes over the selected items before it deletes them for
  good. An SSD or a snapshot may still keep old data.
- `.icloud` placeholders and `.lock` files have icons.
- Rotate Left and Rotate Right, in the menu of JPEG and PNG pictures, turn the
  selected ones without losing quality; R and Shift+R do the same in Quick Look.
  Undo turns them back.
- New from Template, in the menu of a folder's empty area, makes a new file from
  one in your templates folder.
- The details view has three more columns, off until chosen in the header's menu:
  the dimensions of pictures and films, the length of music and films, and the
  artist. They are read in the background, for the rows shown first.
- Extract from Archive, in an archive's menu, lists what is in it: type part of a
  name and press Enter, and that one file or folder is extracted beside the
  archive. A protected archive asks for its password.
- Find Duplicate Files, in the menu of a folder's empty area, lists the files in
  the folder and below that hold exactly the same, the largest first, with the
  group each is in. `is:duplicate` in the filter does the same, along with names,
  sizes and types; empty files and hard links are left out.
- Find Empty Folders and Find Broken Links, in the same menu, list the folders that
  hold nothing and the links whose target is not there, in the folder and below.
  `is:empty` and `is:broken` in the filter do the same.
- Check copies, a setting, reads what is pasted or dropped back from the disk and
  compares it with what was read of the original. A copy that differs is removed,
  and files says so; a move to another disk then keeps the original.
- Show What Takes Up Space, in the same menu, measures every folder and shows
  each row's share of the space, as a bar and in the size column, the largest
  first. It stays on in the folders opened from there, until chosen again.
- A search in the files' text also looks into Word, Excel, PowerPoint and
  LibreOffice documents and e-books that are not encrypted. Quick Look then opens
  at what was found.
- Extract asks for the password of a protected ZIP or 7z archive, and again while
  it is wrong. The password is handed to the work alone and kept nowhere.
- Extract also opens tar archives, as they are or compressed with gzip, bzip2 or
  XZ (`.tar.xz`, `.tgz`, `.tbz2` ...), and single `.gz`, `.bz2` and `.xz` files;
  Quick Look shows what `.tar.xz` and `.tar.bz2` archives hold.
- Quick Look shows the text of Word, Excel, PowerPoint and LibreOffice
  documents, in lines without their fonts, pictures and columns; it can be
  searched, selected and copied.
- Quick Look reads e-books: after the cover, Page Down, the wheel or the page
  buttons go on to the text, and back from its start. The text of a book that
  is encrypted, as bought ones often are, cannot be shown.
- Quick Look shows what an archive holds, with the sizes, without extracting
  it: ZIP, 7z, RAR, ISO images, cpio, and tar, also compressed with gzip or
  Zstandard.
- A text in Quick Look keeps its place when the folder is read again.
- E-books packed with the folder they were unpacked in, or as an e-book inside
  another archive, show their cover, as do those that only name the page it is
  on, and those bought from Apple, whose own pictures are encrypted.
- A picture whose file is larger than 16 MB no longer keeps every picture in its
  folder from being shown.
- Some 550 more file types have their icon and are listed as what they are:
  office templates and macro documents, DjVu, PostScript, Visio, drawings and
  pictures of many programs, playlists, archives, disk images, packages, fonts,
  source code, settings and databases. Where one ending has two meanings, as
  `.pub`, `.pot`, `.dts` and `.vhd`, what the file holds decides.
- More music and film files have their icon and are listed as what they are,
  among them M4P and M4R, Monkey's Audio, WavPack, AMR, CAF, AU, 3G2, MXF and
  RealMedia.
- Quick Look plays films, with the controls it has for music: their pictures
  are shown as large as the window allows, paused or moved the picture at that
  place, and while the slider is dragged those it passes. Which formats can be
  played is videolib's to say.
- Quick Look plays music files: under the cover stand a button to play and
  pause, a slider for the position with the time played and the length, and
  one for the volume. P plays and pauses, Shift with the left and right arrows
  moves five seconds, and Shift with up and down sets the volume. One sound
  plays at a time, and closing the preview or showing another file ends it.
- The command Extract Text, in the command palette, finds all text in the
  selected files and shows it in a window of its own, under the files' names.
  Every file is read to its end, whatever its type: text in old character
  sets and in two bytes a character is recognised between other data, and
  what is compressed in a file is unpacked first. It is meant for documents
  whose program no longer runs.
- The windows and tabs open are kept while Files runs, too, so they open
  again at the next start when it could not end by itself: after a crash, the
  display server's included, or a computer switched off. Changes of the last
  few seconds may be missing.
- The searches in Quick Look and in the compare window take regular
  expressions: the search bar's `.*` button stands beside their field, and so
  does the one that opens the helper for putting an expression together. An
  expression matches within one line, whatever the case, and the helper shows
  which lines of the open text match. One that takes too long to search for
  is cut short; the count of matches then ends in an ellipsis.
- Screen readers find the zoom slider, in the main window and in Quick Look,
  as a slider: they read its value and range, and can change it.
- A helper for regular expressions, opened by the button beside `.*` in the
  search bar: blocks such as text, digits, a date or one of several words are
  put together, each with how often it occurs and all with where in the name
  they stand. It says whether the expression is valid, or what is wrong at
  which character, and shows which names in the folder match. The expression
  can be typed too, and tried on a text.
- The search bar's Save and Reset buttons are toolbar buttons with an icon,
  named by their tooltips, so the bar fits narrower windows in one row.
- A saved search keeps how its results are sorted, and in which direction,
  and sorts them so when it is opened. The sorting used otherwise comes back
  when the folder is left. One saved before keeps none until it is saved again.
- A search looks at everything below its folder: it no longer ends after
  100,000 files and folders, nor a search of contents after 20,000 files. It
  shows up to 10,000 results rather than 1,000, and says when there are more.
  Renaming or deleting among the results of a search that looked at more than
  100,000 files and folders does not run it again: the results stay as they
  are, with the change.
- The folders open in the folder tree stay open when a favorite or a saved
  search is added, renamed or removed.
- A search can be saved under a name: the search bar's Save button keeps the
  words and everything chosen in the bar. Saved searches are in the drive
  selector and the folder tree, below the favorites; choosing one goes to the
  folder it was saved for and searches again. A right click on it in the tree
  renames or removes it. They are in the settings file, in a section earlier
  versions do not read: they refuse the file.
- A search shows its results as it finds them, with no dialog over the
  window: they can be scrolled, selected, looked into and opened while it goes
  on. The bottom bar says how many were found, and its Stop button, or Escape,
  ends the search and keeps them, with a notice that not everything was
  searched. Another search or another folder ends it too; renaming, deleting
  or copying among the results stops it first and keeps them.
- Search results in the details view have a column with the folder each is in;
  other views say it in the tooltip.
- A search of contents reads text files to their end, up to 1 GB each, and
  the text of PDF files. Scanned PDFs without text, and those with a
  password, are not found.
- The results of a search of contents say where the words are: a column in
  the details view, the tooltip and the info pane show the line or the page
  and the text around it. Quick Look opens a result at that place, the words
  marked; F3 goes on to the next, also far down in a long text.
- The text in every text field can be selected, as a file's new name can: the
  path, the filter, the owner and group, the command palette, the settings
  and the searches in Quick Look and the compare window. Use the mouse, a
  double click (a word), Shift and the caret keys, or Ctrl+A. Ctrl+C and
  Ctrl+X copy and cut it, and Ctrl+V pastes the clipboard's text into any
  text field.
- Compress Zstandard, in the right-click menu above Compress Zip, packs the
  selection into a `.tar.zst` archive. Extract opens `.tar.zst`, `.tzst` and
  single `.zst` files too. Links in such an archive are made only where they
  lead to a place inside it; what is left out is said.
- F7 (Cycle Theme, also in the command palette) changes the colour theme
  to the next of dark, light and high contrast, as in the PDF viewer, and
  saves it as the settings pane's Theme field does.
- The drive selector marks a favorite with the star over its icon, as the
  file list does, not with one before its name. The folder tree shows a
  folder icon before each name, with the star on a favorite's; it no
  longer lists favorites that are files.
- The folder tree has a button in the toolbar, beside the drive selector's
  and lit while the tree is open, and a shortcut, F9.
- The drive selector is half as wide, and wider only when a name needs it.
- Quick Look searches the text it shows: Ctrl+F, or a click in the field at
  the right of its toolbar, then type. Every match is marked and counted,
  Return and F3 show the next, with Shift the one before, and Escape ends
  the search. It covers what the preview has read of the file, not images.
- Quick Look shows PDF files: each page fitted to the window, or larger and
  still sharp when zoomed in. Page Up, Page Down, the wheel and the arrows
  in the toolbar turn the pages, and the search covers the whole document
  and marks what it finds on the page. A scanned document without text can
  be shown but not searched; one locked by a password shows only its
  details. A damaged PDF is repaired as it is read where that can be done.
  Pages whose colours are given by a small formula, as several PDF printers
  write them, are shown, in Quick Look and as thumbnails. So are
  documents that give a setting twice, as some CAD programs write them; the
  last one counts.
- Quick Look prints what it shows: the printer button in its toolbar, or
  Ctrl+P, asks for the printer, the copies and one side or both, and says how
  many pages it takes. The whole file is read for it, also where the preview
  shows only its beginning: a text or source file is printed dark on white
  with its colours, its name and the page number at the top of each page, an
  image fitted to one page, a PDF with all its pages. A text of more than
  1,000 pages is refused.
- The Quick Look window has a bottom bar like the main window's: the file's
  size, how many lines a text has or how many pixels an image, the filetype,
  and a slider for the zoom with the percentage beside it, from 25 % to
  800 %. Zooming a text now enlarges the text alone, no longer the toolbar.
- A menu or tooltip opened over the text in Quick Look hides the text under it.
- The compare window has a toolbar that looks as a files window's: its
  buttons are icons with a tooltip naming their key, and Ctrl+F or a click in
  its field searches both files, the matches marked on both sides. Enter or
  F3 goes to the next match, with Shift to the previous one, and Escape ends
  the search. The whitespace button is lit while whitespace counts.
- The text and the view icons in the bottom bar, a window's and Quick Look's,
  are centred in it; they sat a pixel high.
- The compare window's keys go by what the keyboard layout prints on them: on
  a German keyboard Ctrl+Z undid nothing, and Ctrl+Y did.
- The scroll bar of the compare window can be dragged, and a press beside its
  thumb goes a page on.
- A tooltip in Quick Look shows its text again, and no longer blanks lines of
  the file.
- Dragged close to an image's original size, the zoom slider in Quick Look
  snaps to it ("1:1"), where the image is sharpest.
- The zoom sliders have dividers at regular intervals; in Quick Look they mark
  25, 50, 100, 200, 400 and 800 %.
- A quick click on the zoom slider is no longer missed.
- The arrow of a folder cut off at the end of the details view no longer lies
  on the bottom bar.
- Text shown in Quick Look can be selected and copied: drag over it,
  double-click a word, click three times for a line, or Shift+click to go
  on to there; dragged past the top or bottom it scrolls along. Ctrl+C or
  Copy in the right-click menu copies the text selected, not the file, and
  Ctrl+A or Select All selects all that the preview has read. In a PDF it
  works on the page shown. Escape or a click elsewhere clears it.
- Syntax colors, in the settings under Appearance, chooses the colours of
  the text and code Quick Look shows: Solarized Dark or Light, Monokai,
  GitHub Dark or Light, or the same as the theme, as before.
- Log files (`.log`, `.log.1`, `syslog`) are coloured in Quick Look and in
  their thumbnails: errors red, warnings yellow and success green, with the
  times, tags, headings and numbers set apart. A log that counts to none
  ("0 errors") shows no red.
- The font in the settings is a dropdown: click it (or press Enter, Space
  or Alt+Down on it) for a list of every installed fixed-width font, in
  place of all of them side by side, cut short. A typed letter jumps to
  the next font it begins, Enter or a click chooses, Escape closes only
  the list.
- Select Matching (Ctrl+Alt+S, also in the right-click menu of empty
  space) selects the items whose names match a pattern such as `*.jpg`,
  in any case; several patterns go apart by `;`.
- Split View (F3) shows a second pane beside the first, each with its
  own folder and tabs. A click on a pane, or F6, makes it the active one,
  marked by a line along its top. Drag files onto the other pane, or use
  Copy and Move to Other Pane in the right-click menu, to put them in the
  folder it shows. Closing a pane's last tab closes the pane. A window
  split when files ends opens split again, with both panes' tabs.
- Drag files out of the window into another program (a file manager, an
  editor, a mail program): it copies them, or moves them with Shift held
  when it can (on macOS by Finder's rules: Option copies, Command moves).
  Escape or a drop where nothing takes them cancels. On Linux (under X11,
  and under Wayland through XWayland), Windows and macOS.
- On a Wayland desktop with XWayland, files uses XWayland with GLFW 3.4
  too, which would choose Wayland itself: dragging files out, and tabs
  between windows with their place marked, need it. Without XWayland it
  runs on Wayland, where a tab dropped on another window still moves into
  it but no mark shows where.
- PDF documents show their first page as their thumbnail, rendered in
  Ada by pdflib; a file named .pdf that is no PDF keeps its icon. Text in
  a standard font (Helvetica, Times, Courier and the like) that a PDF does
  not carry is drawn with the URW base35 fonts, installed with files under
  share/pdf-fonts with their licence (AGPL-3.0 with a font exception).
- Videos show a frame a tenth of the way in as their thumbnail, decoded in
  Ada by videolib: H.264, MPEG-1, MPEG-2, MPEG-4 (Xvid, DivX), VP8, VP9, FFV1,
  Motion JPEG, Theora, Windows Media (VC-1), Flash video, ProRes and DNxHD,
  among others, in MKV, WebM, MP4, MOV, MXF, AVI, OGV, WMV and FLV files, MPEG recordings, IVF and
  Y4M. A video in a codec it does not decode, such as H.265 or AV1, keeps its
  icon.
- The bottom bar has an icon size slider beside the Info button: drag
  it, or click along it, to size the icons of the view you are in. Each
  view keeps its own size; Ctrl + mouse wheel moves the same slider.
- In the details list a folder opens in place, as in Dolphin: click the
  arrow beside it, or press Right, and its contents show beneath it,
  indented; click again, or press Left, to close it. Left on an item goes
  to the folder it is in. Opened folders keep the list's sort and are
  read again when the list reloads; they close when you leave the folder,
  group the list or switch to icons.
- Ctrl with the mouse wheel, or Ctrl with + and -, zooms the icons and
  their text: a step at a time from half to three times their size. The
  text under large icons is never smaller than the window's own, whose size
  is set in the settings window. Ctrl+0 gives them their own size again. Large icons, small icons and details
  each keep their own zoom, saved for the next start.
- Text files (source code, notes, settings, a Makefile or README) show
  a page of their first lines as their thumbnail, as images show their
  picture, with source code coloured as Quick Look colours it. A file
  named as text that holds binary bytes keeps its icon.
- In a git repository, files and folders carry a round mark at the
  bottom-left of their icon: a pencil for changed, a plus for added, a plus
  in a ring for new and not yet added, an exclamation mark for in conflict, a
  minus for ignored. A tooltip on the icon says so in words. A folder shows the strongest of what
  it holds. The repository is read in Ada, so git need not be installed.
- Open as Administrator (a folder's right-click menu, and the empty
  space's for the folder shown) opens it in a new window with the
  administrator's rights, after the system asks: pkexec on Linux, User
  Account Control on Windows. macOS has no such thing, so it is not
  offered there.
- Connect to Server (Ctrl+K) opens a folder on another computer:
  smb://server/share, sftp://user@server/folder, \\server\share and the
  like. The system asks for a password in its own dialog (kio-fuse or
  GVfs on Linux, mount volume on macOS, the credential dialog on
  Windows); the ten servers used last are offered again.
- The filter field and searches take terms besides a name: size>10M,
  size<500k, modified<7d (changed in the last week), modified>1y and
  type:image, audio, video, document, archive, file or folder. Also
  in:Documents (a folder to search, by name or path), label:red (a colour
  label, in English or the window's language), modified:2026-12 and
  modified:2026-12-01..2026-12-24.
- Several words in the filter field match in any order ("test image" finds
  image_test.png), as do words anywhere in a file when its contents are
  searched. "an exact phrase" stays together, -word leaves items out, and
  *.pdf or image?.png match the whole name.
- The search bar (Ctrl+Shift+F, or the button beside the filter field)
  has menus for where to search, whether in names or contents, and for
  type, age and size; its .* button takes the text as a regular
  expression, and Reset takes everything back. Escape puts it away. It
  replaces the button that turned the search between the folder, the
  subfolders and the contents. Ctrl+Shift+F cleared the filter before;
  that is the bar's Reset and the palette's Clear Filter, which can be
  given a shortcut of its own in the settings.
- Enter in the filter field runs the search again where it looks further
  than the folder shown.
- Compute Checksum (in a file's right-click menu and the palette) shows
  the file's SHA-256 in the info pane, read in the background.
- Rename Many (Shift+F2, also in the right-click menu when several items
  are selected) renames the selection at once: `###` numbers the items,
  `*` keeps the old name, and `old/new` replaces text in every name. Each
  new name shows before Enter renames, and a rename that would give two
  items one name, or take one already in the folder, is not done.
- Tabs and new windows. Ctrl+T opens a tab showing the same folder,
  Ctrl+W closes it (the window, at the last), Ctrl+Tab and Ctrl+Shift+Tab
  (or Ctrl+Page Down and Ctrl+Page Up) move between tabs. A tab
  bar at the window's top shows each tab's folder, the toolbar
  with its path and filter below it as part of the shown tab; a click shows
  it, its × or a middle click closes it, the + after the last opens one,
  and resting the pointer on a tab shows its whole path. Tabs too many to
  read side by side are scrolled by the arrows at the bar's ends or the
  wheel, the shown one brought into view. Screen readers can switch tabs
  and press the bar's buttons. Ctrl+Shift+T, also in a tab's right-click
  menu, opens the tab closed last again where it was, then the one before
  it, up to 25 a window, each with its selection, scroll position and Back
  and Forward. A window closed hands its tabs to another one open, and files
  started again can still open the tabs closed before, just as they were.
  A tab switched to always shows its own files: it could show the last
  tab's until something changed. Ctrl+Alt+N opens a new window on the same folder,
  and a selected folder's right-click menu has Open in New Tab and Open
  in New Window.
- Windows and tabs are kept: files started with no folder named opens
  every window open when it last ended, a single folder too, each with its
  tabs and the same one shown, each tab with its selection, scroll
  position and Back and Forward (folders since removed are left out).
  They are kept in session.conf, beside the settings, and taken once: a second files
  started meanwhile opens as a plain start. `--new-window` opens a window
  of its own instead.
- MPEG recordings (.mpg, .vob, .mts and others) get a frame as their
  thumbnail, as other videos do.
- The first ten saved searches are in the menu of the program's icon, each
  opening in a window of its own, as `files --search=NAME` does: under a
  heading of their own on Windows, after a line on macOS and in KDE.
- Files Homepage on the program's icon, below New Window: it opens Files'
  page on GitHub in the browser, as `files --homepage` does.
- New Window on the program's icon: the taskbar button's jump list on
  Windows, the Dock icon's menu on macOS, the desktop entry's action, with
  Files' own icon beside it, on Linux. The icon also lists the ten folders used last (a file opened
  counts as its folder); choosing one opens it. On Linux they go into a
  copy of files.desktop in ~/.local/share/applications, marked as
  written by files: a copy of the user's own there is left alone, and
  once files is uninstalled its TryExec hides the copy.
- A tab dragged along the tab bar moves there; dragged below the toolbar
  or out of the window, it moves into a window of its own, keeping its
  selection and history; let go over another window's tab bar or toolbar,
  it moves into that window (its own closes, if it was the only tab). Held
  over the bar's arrows, it scrolls the bar. While it is dragged, a bar
  marks where it would go, in the other window too. Files dragged
  onto another tab go into that tab's folder (Ctrl copies), as onto a
  folder. A right click on a tab offers New Tab, Close Tab, Close Other
  Tabs, Close Tabs to the Right, Split View and Move Tab to New Window.
- The preview opens in a window of its own. Previewing another item
  shows it in that window; a folder opened from it turns the window into
  a file window. Ctrl with +, - and 0, or Ctrl with the wheel, zooms the
  preview: text is drawn larger or smaller, an image is enlarged from its
  middle, and the wheel (with Shift, sideways) moves the part shown.
- Settings, Appearance has a Font choice: Automatic, or any installed
  monospaced font by name (Liberation Mono and the fonts inside collections,
  such as Noto Sans Mono CJK, included). The settings window shows each font
  as it is stepped to; the other windows take it when it is saved.
- Full screen: F11, or the preview's Full screen button, shows a window
  over the whole screen; F11 again or Escape leaves it.
- An image preview has a Full size button: the image is shown at its own
  size, one image pixel to one screen pixel, with scroll bars where it is
  larger than the window; their thumbs can be dragged, a press elsewhere
  on a bar brings its thumb there, and the wheel (with Shift, sideways)
  scrolls it. The
  button again, or a zoom step, fits it to the window.
- The keyboard selects as other file managers do: Shift with Home, End,
  Page Up or Page Down extends the selection from where it began; Ctrl
  with an arrow, Home, End or a page key moves a keyboard cursor (a thin
  frame around the item) without changing the selection, and Ctrl+Space
  selects the item there or takes it out. The next plain or Shift arrow
  goes on from the cursor.
- Ctrl+Shift+A (Deselect All) in a rename field ends the text selection,
  leaving the name and the caret as they are.
- Photos preview and get their thumbnails several times faster: a large
  JPEG is decoded at a half, a quarter or an eighth of its size when no
  more is wanted, where the whole picture was decoded, turned and scaled.
- Large PNG pictures preview more than twice as fast, and every opaque
  picture is scaled to its preview or thumbnail in less time.
- A folder's missing thumbnails are made several at a time, on up to four
  cores; a photo whose camera stored a preview in it gets its thumbnail
  from that preview.
- The downloads are built optimised (Alire's release profile), so
  everything runs faster; the tests still run against the checked build.
- Opening a file says so: the bottom bar shows "Opening <name> …" for five
  seconds after the file is handed to its application, since an
  application can take long to show its window.
- The settings open in a window of their own instead of over the file
  list. Calling for them again brings that window to the front; it closes
  with its close button, Escape, or when the last file window closes.
- Two selected files can be compared: the right-click menu offers Compare
  for exactly two files, which opens a window of its own with the two texts
  side by side, their changes tinted and the differing part of a changed
  line marked. A change is copied to the other side by its arrow (or
  Alt+Left / Alt+Right), taken back with Undo, and a changed side saved
  over its file with Save (Ctrl+S). N and P go to the next and previous
  change. `files --diff A B` opens the same window from a terminal.
  Whitespace is ignored unless asked: lines that differ only in it are no
  change, a button in the toolbar (or W) compares it again, and files that
  differ in nothing else are said to differ only in whitespace.
- Archives, sound, film, PDFs, documents and spreadsheets have icons of
  their own, each in its own colour, where they showed the "?" or the plain
  text page. A settings file from an earlier version maps them to those; they
  are drawn as what they are all the same.
- Common extensions are known without the settings listing them: `gif`,
  `bmp`, `webp`, `tiff`, `csv`, `html`, `mkv`, `flac`, `7z`, `xls` and others.
- In the large view a name too long for one line takes two, broken at a
  space or before the extension.

### Changed

- The settings' buttons for the previous, next, new and removed entry of a
  list (filetypes, icons, actions) are icons as the toolbar's, with their
  names as tooltips.
- The bottom bar counts the visible items first, then the hidden and the
  selected ones.
- Quick Look shows a PDF's page several times faster: it is drawn on several
  processors at once, its pictures only as fine as they are shown, and the
  document is kept open while it is shown, so zooming and turning its pages do
  not read it again. A PDF that stays selected for a moment is got ready
  before it is opened. Until a preview is there, the file's thumbnail is shown
  smoothly enlarged.
- A file without an extension is presumed to be a text: it has the text icon,
  a page of its first lines as its thumbnail, and opens as a text does. One
  that holds something else is shown as that: its first bytes tell a picture,
  a PDF, a LibreOffice or Office document, a web page, an archive or a sound from
  a text.
- A file whose permissions let it be run, as those of files copied from a
  Windows disk do, is shown as a program only if it is a compiled program or a
  script that says what runs it (`#!`); any other shows its own icon and picture.
- LibreOffice documents (texts, spreadsheets, presentations and drawings) have
  the picture of their first page as their thumbnail, which LibreOffice keeps
  in the file. So have music files (MP3, M4A, FLAC, Ogg) their cover, e-books
  (EPUB) theirs, and drawings of Krita and OpenRaster and models of FreeCAD
  and 3MF the preview saved in them. Quick Look shows the same picture large.
- Camera raw photos (CR2, CR3, NEF, ARW, DNG, RAF, ORF, RW2, PEF, SRW) show the
  photo the camera saved in them, Photoshop files their finished picture,
  Blender scenes, Word, Excel, PowerPoint, Pages, Numbers and Keynote documents
  the preview saved in them, where there is one, comic books (CBZ) their first
  page, and Illustrator files saved with a PDF theirs.
- Scans whose pages end in surplus data, as Canon devices write them, are
  shown: such a PDF or JPEG had no thumbnail and no preview.
- Source code and web pages, software packages, e-mails, presentations,
  settings and data (JSON, XML, YAML, TOML, INI), e-books, fonts and 3D models
  have icons of their own.
- Web pages have a globe as their icon, style sheets (CSS, SCSS, Sass, Less)
  colour swatches and SVG drawings a few shapes. TypeScript, Vue and Svelte
  files are known as source code; a `.ts` file that holds a recording is shown
  as a video.
- Disk images, databases, keys and certificates, calendars and contacts,
  subtitles, program libraries and technical drawings have icons of their own,
  and the icon of a video is a film strip. Many more types are known by their
  names, among them HEIC, AVIF, MPEG, WMV, AAC, TGZ, JAR, RTF, Pages, Numbers,
  Fortran, Pascal, Scala and patches.
- Trained AI models have an icon of their own: GGUF, GGML, safetensors,
  PyTorch, ONNX, TensorFlow Lite, Keras and Core ML files, by their names, and
  the first four also by what they hold, as in a download cache or a `.bin`
  file. Data sets (HDF5, NumPy, pickle, Parquet, Arrow) have the database icon.
- Programs for Windows and installers (`.exe`, `.com`, `.run`, `.bin`) have
  the program icon, shortcuts (`.desktop`, `.lnk`, `.url`) the one of a link,
  and `.markdown` files are known as `.md` files are.
- A `.key` file is told by what it holds: a Keynote presentation or a
  security key.
- A picture that cannot be read shows the image icon, where it had a pattern
  of coloured squares. The thumbnails of pictures are made again once.
- An accent stored apart from its letter, as names written on a Mac have
  them, is drawn on its letter: it was over the one before.
- Emoji are drawn in all their colours, and a flag, a skin tone, a family or
  a digit on a key as the one picture it is. Faces were plain discs, and
  joined emoji fell apart into their pieces.
- Korean is drawn where Noto Sans CJK is installed, also a syllable stored as
  its single letters. It was question marks.
- A soft hyphen inside a word is no longer shown.
- Symbols such as a sun, an umbrella or a telephone are drawn in the text's
  colour and one letter wide, unless the text asks for the emoji. They covered
  the letter after them.
- Amharic, Cherokee and mathematical letters are drawn where a Noto font for
  them is installed. They were question marks.
- Hindi, Bengali, Tamil, Tibetan, Burmese, Khmer and the other scripts whose
  letters join, change shape and change places are written as they should be.
  They were drawn letter by letter, some on top of each other.
- Mongolian and Manchu words are written joined, no longer one letter over the
  next.
- Javanese, Balinese, Sundanese, Tai Tham and Manipuri words are written as
  their fonts shape them, signs and stacked letters in their places.
- Adlam and Hanifi Rohingya are written joined, from right to left; Phags-pa,
  Cham, Lepcha, Buginese, Limbu, Chakma and some thirty rarer scripts are
  joined and stacked as their fonts shape them, a stacked letter of Soyombo
  taking no room of its own.
- The right-click menu opens again over large icons whose last row is only
  partly in view: the window could stop drawing until it was scrolled. That
  row's filetype labels and git marks stay at their icons.
- Lao vowel signs and tone marks stand on their letters, not beside them.
- Dhivehi, Manipuri, Santali and about a hundred scripts few names are written
  in, hieroglyphs among them, are drawn where their Noto fonts are installed.
- Urdu, Sindhi, Pashto, Uyghur, Syriac and N'Ko are written with every letter
  joined, and two common letters of Urdu are no longer question marks. Old
  Korean syllables are one shape.
- An accent wider than its letter stands in the middle of it in fonts of
  varying letter widths.
- Hebrew, Thai and Lao letters are evenly spaced: a narrow one had all its
  room on one side. The Arabic lam-alef is joined to the letter before it.
- The icon of a program shows its play symbol, larger and without the bar
  below it: it was drawn green on green.
- Thumbnails are resized smoothly to the size they are shown at. Pixels were
  dropped or doubled before, which broke the letters of a page of text and
  the thin lines of a picture.
- A text file's thumbnail is drawn at twice its size and reduced, so its
  letters are cleaner and darker. The thumbnails there are of text files are
  drawn again once.
- A tab is half as wide as it was, and wider when its folder's name needs
  the room.
- Text can be selected and copied in the compare window as in Quick Look: by
  dragging, a double click for a word, a triple click or one on a line's
  number for the line, Shift+click, Ctrl+A and Ctrl+C, or its right-click menu.
- A search that finds nothing is shown in red: in the filter field, the
  command palette, Quick Look and the compare window.
- The compare window's texts are on the same dark or light page as Quick
  Look's, so their line numbers are easier to read.
- A text in Quick Look has its lines numbered. The numbers are not part of
  what is selected or copied; a click on one selects its line, a drag from it
  several.
- A favorite's star is in the middle of its icon, and larger; it was a small
  one in the folder's tab.
- The toolbar's icons, the path's chevrons and the favorite star are level
  with the text in the fields beside them.
- The tooltip of a tab's close button says Close Tab, not the tab's path.
- Quick Look has a toolbar, the same as a window's, at the top of its
  window: icons that open the item and make the window full screen, and
  over an image one that shows it at its own size, in place of the text
  buttons at the right.
- Every scrollbar is the same one, twice as wide as the file list's was,
  and what it scrolls ends beside it, never under it.
- Menus, dialogs, tooltips, text fields, close buttons and the ring around
  what has the keyboard look the same everywhere: menus and dialogs are
  the grey of the other panels in place of near black, and the ring is the
  selection's blue in every theme.
- files takes far less memory: a freshly opened window allocates some 30
  MB instead of 135, and its folder watch, now a small program of its own
  (`files-watch`), 1 instead of 23. The fallback fonts are used from their
  files rather than copied, the screen reader's tree takes room for the
  window's elements and not for 65,536 of them, only the date and number
  formats in use are read, the translated texts are kept in a compact
  form, and memory the start freed is given back to the system.
- Every text button looks the same: Quick Look's, the paste dialogs', the
  compare window's, the settings' and the folder picker's have one height,
  one padding and one set of colours, and are as wide as their labels.
- Quick Look's scroll bars run along the edges of its window, with no margin
  beside them.
- The toolbar's home and delete icons are no taller than the ones beside them.
- The program for Linux is a fifth smaller: code nothing uses is left out.
- The folders in the path field stand closer together: some 30% less space
  on either side of the sign between them. Folders left out of a long path
  show as one ellipsis character instead of three full stops.
- The star that makes the folder shown a favorite is at the right end of
  the path field, no longer in front of the path.
- The icons of files and folders are defined in guikit (`Guikit.File_Icons`),
  where archive and search draw the same ones; files' `.icon` files and their
  look are unchanged.

- Text is set tighter: a letter's cell is half the line height where it was
  three fifths, which spaced every label out like a terminal.
- The toolbar's home, back, forward, up, new and delete icons are drawn in
  thin strokes where they were solid blocks.
- The path bar parts its folders with a small drawn chevron, not a ">".
- The view switcher in the bottom bar shows a picture of each view (rows, a
  grid, a table) in place of the words; the tooltip and a screen reader name
  them as before. The bar's fields have more room around their text.
- A file whose kind is not known shows a blank page, not a "?".
- What is drawn on a page icon -- lines of text, a table -- is cut out in the
  list's own colour, so it shows at the size of a row in every theme.
- The extension tab on a large icon is dark with light letters where it was
  the brightest thing in the list. A file shown by its thumbnail has it too,
  at the picture's corner.
- A selected item has a quieter fill with a bar in the selection colour at
  its edge, so its name stays the thing read.
- The item under the pointer is shaded more lightly than a button is.
- The details view is lighter: the rows alternate in shade without a line
  under each, and the column lines stay in the header, where a column is
  resized.
- The drive selector names each drive and mount by itself alone, with no
  "Drive:", "Mount:" or "Network:" in front.
- A tooltip shows only once the pointer has rested on something for half a
  second; moving across the window no longer flashes tooltips.
- The empty search field reads "find", with no ellipsis, in every language.
- In the details view the pointer turns into left-right arrows over a column
  header's edge, where dragging resizes the column, and keeps them while
  it is dragged.
- Dragging a details-view column header shows where the column will go: its
  header is tinted and a bar marks the edge it will be dropped at.
- A click on empty space beside the files clears the selection; with Ctrl or
  Shift held it keeps it, and a drag from there still selects with a
  rectangle.
- Thumbnails appear one by one as they are made, instead of all at once
  when the whole folder is done.
- Folders have a new icon with rounded corners, a sheet of paper showing in
  them; an icon carried along while dragging looks like the one in the list.
  Files' own icon, in the taskbar, the menu and the installers, is the same
  folder.
- An empty folder shows an empty folder icon: the folder's outline with
  nothing inside. A hidden file a file manager keeps its own notes in, such
  as `.DS_Store`, does not count. Folders on a network drive keep the
  ordinary icon, so listing them does not wait on the network.

### Fixed

- Two large texts, up to 16 MiB each, can be compared: past a few they were said
  to be unreadable. Text packed several times over is found on Windows too.
- The message that no item is selected goes once something is selected; it
  stayed until the next command. Enter, Space, Delete and Backspace pressed
  with nothing selected do nothing instead of showing it.
- A folder whose last row lacks only the empty margin under it scrolls
  nowhere and shows no scrollbar, and a scrollbar's thumb is as long as
  the way the view scrolls says.
- An item in the row cut off at the bottom of the view is clicked, opened by
  a double click, right-clicked and dropped on; it was drawn only.
- The bottom bar counts a folder's hidden files while they are not shown,
  too; it said there were none.
- The scrollbars of the settings, the command palette, the regular expression
  helper and an open list are dragged, and a press beside the thumb turns a
  page.
- In the large icons, the tab that names a file's type is as far down on a
  flat picture as on the others of its row, and a picture's frame ends where
  an icon does, no longer a pixel below that tab.
- A text in an older encoding (Windows-1252, Latin-1) or in UTF-16 has a
  page of its text as its thumbnail, as one in UTF-8 does.
- A search below a folder named with `in:` finds what is in it when the path
  goes through a link, says when there is no such folder, and runs when a
  saved search with one is opened.
- A regular expression is tried over the whole of a file's contents, and one
  that matches a very long line no longer ends the search.
- Results of a search stay as they were found when they are read again: those
  in a renamed folder, those brought back with Undo, those in hidden folders.
- Quick Look shows the line a search found after very long lines too, and a
  click on a file gives the list the keyboard back from the search bar.
- The regular expression helper is drawn again with every letter typed, key and
  move of the pointer in it, rather than when something else is.
- `files --list-recoveries`, `--recover` and `--discard-recovery` end with
  their own exit status. They did their work, then reported an unknown option.
- Ctrl+V in the compare window's search with no text on the clipboard no
  longer ends the window, unsaved changes with it.
- A zoomed page or image in Quick Look stays as it is while its folder
  changes, a zoom step from full size goes on from the size seen, and one
  zoomed out and in again grows where the pointer is.
- In a right-to-left window, a zoomed page or image in Quick Look follows the
  pointer as it is dragged sideways and zoomed.
- A print job is not shown as being sent after it was, and the printers are
  found, when files starts a helper at the same moment.
- A PDF in Quick Look follows the zoom slider at once, at every zoom: its
  page is stretched until it is drawn sharp for the new size, which can
  take seconds. Before, nothing moved until then, and far zoomed in the
  page grew no more.
- An image in Quick Look is sharp in a large window and zoomed in: it was
  enlarged from a small copy. Zoomed in, it uses the whole window and has
  scroll bars.
- Ctrl with the wheel in Quick Look zooms towards the pointer, and an image
  larger than the window is dragged about in it. So is a PDF's page with
  Ctrl held or with the middle mouse button.
- A PDF in Quick Look is sharp at every zoom, and its next page is drawn
  before it is turned to.
- A tooltip over a picture in Quick Look has its background again, so it
  can be read.
- The full-size button of a Quick Look preview shows the image at its own
  size, and it and the full-screen button answer a click.
- The scroll bars of a Quick Look preview, a text's and a full-size
  image's, can be dragged, and a text of long lines scrolls to its end.
- On Linux, files keeps working in a window left open while the program is
  updated or built again. It said "Directory could not be loaded" each time
  it read a folder until it was started again.
- With the bottom bar's totals shown and nothing selected, the folders'
  full sizes are kept: they were forgotten whenever the rows changed, so
  every folder was counted again and again and the list flickered.
- The file list fills its view to the bottom bar: the row after the
  last whole one is drawn cut off there, where an empty band up to a row
  high (and a padding strip above the bar) used to be.
- With the bottom bar's totals shown, a sort by size orders folders by
  the full size their row shows, among the files, each taking its place
  as it is counted; they were kept after the files, by name.
- Thumbnails made by an earlier version's image decoding are no longer
  shown: a photo kept an upside-down thumbnail from before its rotation
  was honoured. They are made afresh.
- Text in the toolbar, the bottom bar and the details header is centred in
  its field with every font; on Windows it sat near the top.
- A network drive in the drive selector is named by its letter and the
  share it is mapped to, such as "Z:\ (\\server\share)", rather than
  showing "root.network_mount".

## [0.1.2] - 2026-12-14

### Changed
- Screen-reader support goes through guikit's shared accessibility layer, which
  the other guikit apps use too. The command palette's results are announced as
  a list.

### Fixed
- On a host with several Vulkan devices files draws on the best GPU (a
  separate card, then built-in graphics), not the first one listed. On a
  Windows 11 machine whose first device was a Direct3D 12 translation, the
  window took minutes to open and then stayed empty.
- On Windows with mapped network drives, files took about 100 seconds to open
  its window and then hung on every refresh, leaving the window blank: listing
  the places it shows, it asked each drive whether it was there, and a
  disconnected network drive answers only after Windows has tried to
  reconnect. Network drives and shares are now listed without being asked.
- On a Windows PC in a company domain, listing a folder took about a second
  per entry: reading each entry's permissions asked the domain controller.
  They are now read from the entry itself.
- A display listing many colour formats (HDR, wide gamut) no longer leaves the
  window empty.
- On a Windows PC with an AMD Radeon graphics chip files opened an empty
  window: it relied on a Vulkan 1.1 feature without asking for Vulkan 1.1.
- A start-up that draws its first frame late, or not at all, is described in
  the error log: the steps of start-up with their times, and the graphics
  device's state. The Windows installer adds a "Files error log" Start-menu
  entry that opens the log's folder.

## [0.1.1] - 2026-12-13

### Fixed
- SVG files (`.svg`, and gzipped `.svgz`) get thumbnails and a Quick Look
  image preview. imagelib drew them already, but files only treated a file
  as an image by a list of raster extensions, which had no SVG.
- Moving the pointer out of the window drops the hover highlight. On Wayland
  the row last under the pointer stayed highlighted, since no motion is
  reported outside the window; files now follows the window system's
  report that the pointer left.
- File icons no longer have a thin vertical gap down the middle. An icon
  page is drawn as two rectangles, and each one's size was rounded down on
  its own, so at most icon sizes they missed each other by a pixel.
- The search field stands as far from the path field as from the scope
  chip on its other side: one margin each. The gap to the path field was
  two margins, since both fields kept their own inset.

## [0.1.0] - 2026-12-13

### Added
- The Files icon everywhere the systems show one. `files.exe` carries it as
  a resource (windres, from `packaging/windows/files.rc`), so Explorer, the
  Start menu and the taskbar show it, and the setup program does too; the
  macOS `.app` and its disk image show it in Finder, the Dock and
  Launchpad. Under X11 the window icon is now drawn from the same SVG
  instead of rectangles in code. The `.ico` and `.icns` are drawn from
  `share/icons/hicolor/scalable/apps/files.svg` by `tools/bin/make_icons`,
  and `release_check` fails when they no longer match it -- and when the
  manifests' operating-system-specific actions differ.
- CI packages the installed tree for Linux, Windows and macOS (Apple silicon
  and Intel) on every push to `main`, and a `v*` tag matching `alire.toml`'s
  version publishes the packages as a GitHub release. On Windows GLFW and
  the other DLLs travel with the program; elsewhere `INSTALL.md` names the
  packages to install.
- Installers alongside the archives: a `.deb` and an `.rpm` (installing to
  `/opt/files` with the menu entry, icon and AppStream metadata, their
  dependencies read from the binary), a Windows setup program (Inno Setup)
  and a macOS `.dmg` whose `Files.app` carries GLFW, the Vulkan loader and
  MoltenVK. None is signed by a paid certificate. They are built by
  `tools/package_installers`, an Ada program on project_tools'
  `Project_Tools.Packaging`.
- What goes wrong is also written to a log file, since Files started from a
  menu has no visible standard error on Windows or macOS: startup errors, a
  desktop that will not open a window, an operation that cannot be
  recovered, window event-loop failures (the first 20 of a run, with or
  without `FILES_DIAGNOSTICS`) and a crash with its traceback
  (`Guikit.Error_Log`). The file is `files/files.log` in `~/.local/state`
  (or `$XDG_STATE_HOME`) on Linux, `~/Library/Logs` on macOS and
  `%LOCALAPPDATA%` on Windows (`Hostkit.Fs.Log_Directory`); it is made only
  when there is something to say, and moved aside to `files.old.log` past
  1 MiB.
- On Windows Files is linked for the GUI subsystem, so starting it from
  Explorer, the Start menu or a shortcut opens no console window beside its
  own, not even for a moment. Started from a shell, `--help`, the recovery
  commands and errors still print there
  (`Hostkit.Console.Attach_To_Parent_Console`), but cmd and PowerShell no
  longer wait for it: their prompt returns at once.
- The i18n data is found from the program's real location, so Files started
  through `PATH`, a desktop entry or a symlink (as `/usr/bin/files` is) still
  formats numbers, sizes and dates in the user's language.
- Only the i18n data Files reads is bundled into `share/i18n`: formats,
  units and normalization, 64 MB of the 315 MB tree. A download is about
  25 MB instead of 57 MB.
- Hebrew and Arabic names read right to left, Arabic letters join, and the
  caret and clicks follow the drawn text.
- The arrow keys move the caret through right-to-left text the way they point
  on the screen; Control+arrows step by word in reading order.
- With an Arabic, Persian, Urdu, Hebrew or Yiddish locale the window is
  mirrored: the folder tree and the info pane swap sides, the toolbar, grid,
  columns and menus run from the right, and Left and Right trade places
  everywhere except in a text field.
- The interface is translated into Arabic, Persian, Urdu, Hebrew and Yiddish.

### Fixed
- A move that fails after copying keeps one Undo entry: undoing it removes the
  copies left beside their sources and restores any replaced originals.
- Names Windows reserves for devices are refused in every form, including
  `COM0`, `LPT0`, and the superscript-digit names such as `COM¹`.
- Long batch operations write their Undo checkpoints at most once a second, and
  a notice says when an operation's Undo is unavailable.
- Searches keep partial results: an unreadable folder or a reached limit shows
  what was found with a "search incomplete" or "search truncated" notice.
- Content search matches non-Latin text that straddles its 64 KiB read limit.
- Open With runs applications marked `Terminal=true` in a terminal and starts
  them in the working directory their `Path=` entry names.
- Quoted values in `locale.conf` are read correctly.
- Drops wait while an overlay is open instead of acting behind it.
- Background jobs no longer drop older Undo history from the window.
- The crash-recovery registry is locked across processes, so concurrent
  instances cannot update it at the same time.
- The folder icon colour follows the light theme.
- Overlay close buttons are localized.
- Windows C bridges now declare the Windows 8 API baseline required for stable
  128-bit file identities, including transport-lease ownership checks.
- Accessibility frames now reach a11y's native provider bootstrap instead of
  being discarded while the provider is waiting for its first root tree.
- Accessibility integration reports the compiled native provider binding, and
  platform documentation reflects Windows' ACL/SID metadata adapter.
- Failed permission restoration after a directory rename rolls back safely or
  retains a private recovery payload, including its original directory mode.
- Cross-filesystem trash verifies source identities and revisions before removal,
  retaining concurrent edits and replacements and rolling back refused copies.
- New files use exclusive creation and refuse dangling symbolic links and collisions.
- Recursive directory traversal releases enumeration buffers before descending,
  allowing deep copies and cleaning staging when the depth limit is exceeded.
- Batch copies and duplicates preserve hard links across selected roots, including
  background transfers and partial Redo retries, while SHA-256 verification refuses
  edited completed copies even when their size and timestamps are preserved.
- Copy execution and Redo reject destinations redirected inside their source
  trees before staging, retaining retryable history instead of recursive copies.
- Read-only directories retain their permissions after copy publication, moves,
  and Undo/Redo; committed moves clean up private read-only source backups.
- Sparse copies and copy-based moves retain holes and trailing logical length.
- Recursive copies and copy-based moves preserve hard-linked symbolic links.
- Trash and replacement Undo retain original restore destinations even when
  sidecars are changed, truncated, or removed.
- Copy-based moves preserve owning users and groups, including symbolic links,
  across repeated Undo and Redo; ownership failures retain the source.
- Recursive copies and cross-filesystem moves preserve hard links within trees.
- Private staging restores owner access and removes inherited default ACLs, so
  restrictive destination templates cannot prevent copies and recovery.
- Staging journals retain root identities captured at creation; cleanup refuses
  replacements, keeps failed records for retry, and guards foreground stages too.
- Helper staging uses write-ahead, per-stage records, so termination cannot hide
  an intended pathname and one torn record cannot block cleanup of other stages.
- Foreground staging owns a managed cleanup journal too; a refused synchronous
  discard is handed to the cleanup helper instead of leaking the temporary tree.
- Cleanup helpers retry durable staging records and remove their own transport,
  so cleanup progresses while the application is otherwise idle. Their retry
  tenure and parent relaunch count are bounded; permanently refused records
  remain durable without keeping an immortal helper process or worker churn.
- Cleanup workers detach through a synchronously reaped launcher, so completing
  during application idleness leaves no child process handle or zombie behind.
- Startup recovery supervises its coordinator and retries recoverable failures
  with capped backoff. If a coordinator cannot launch, its monitor scans in the
  background so startup stays responsive; shutdown interrupts that fallback
  between candidates rather than waiting through its cleanup retry delays.
  A short fallback pass retains unreadable stage records for later retry.
  A normal window close keeps a successful exit status if host I/O prevents
  the recovery monitor from stopping within the shutdown deadline.
- Development-format markers and current transports without a trustworthy
  lease are reported once per process and preserved rather than claimed by a
  second, potentially independent lock. This also includes pre-lease
  directories regardless of age, markerless leases, and malformed published
  markers. Current markers bind the lease file identity, so replacing its
  pathname cannot authorize cleanup of a live job. The desktop also shows an
  error when recovery leaves an unsafe transport in place. Stage cleanup
  rechecks that the held lease still occupies its pathname before removing
  records, and reclassifies a changed claim on its next pass.
- Shutdown waits briefly for the orphan reaper to drain queued helper work;
  an unfinished reaper cannot be reported as stopped. Queue sealing waits for
  all reserved sessions as well as queued work, so a late owner cannot enqueue
  after completion.
- Transport claims distinguish live ownership, grace-period deferral, unsafe
  candidates, and retryable host errors, so recovery retries only useful work.
- Abandoned-transport cleanup acquires an exclusive lease before inspecting
  stages; a live owner's transport cannot be cleaned through the direct helper
  API. Work helpers join a shared lease before reading their request, so an
  orphaned helper still blocks recovery after its parent exits. A helper that
  loses the race to recovery exits without touching the transport. Cleanup
  publishes a durable retiring marker before releasing its exclusive lease
  for final removal, closing the late-helper race while preserving retry.
- Helper shutdown retains stop intent and retries a failed termination request
  until the process exits or a later request succeeds.
- Failed removal of ordinary helper transports is handed to the cleanup worker
  for idle retry instead of being silently forgotten.
- Undo history admission verifies live identities, complete directory revisions,
  and all required reverse and Redo payloads before recording an action. Batch
  growth retains only the exact prefix already verified, so later snapshots
  cannot inherit that trust.
- Restored helper history rejects malformed action shapes, payloads, retry
  records, and completion markers before they can enter the Undo or Redo stacks.
- Cross-filesystem trash restoration uses the same identity-guarded staging;
  cleanup cannot delete an entry substituted at its temporary pathname.
- Copy, restore, and replacement recovery staging is private at creation, so
  files protected by private source directories remain inaccessible to peers.
- Trash and paste-replace Undo verify recorded payload identities and retain
  retryable history when an unrelated entry occupies a backup pathname.
- Copies and copy-based moves preserve pre-read access timestamps, extended
  attributes and POSIX ACLs; metadata failures retain the original source.
- A separate move-commit journal retains Undo after helper result loss even when
  another entry appears at the original source pathname.
- Cross-filesystem moves verify source tree identities and revisions before
  removal, retaining edited or replaced sources and rolling back their copies.
- Permission and ownership Undo/Redo verify filesystem identity before changing
  metadata. POSIX changes use a held descriptor, including for mode-000 files.
- Metadata history captures live previous permission and ownership values;
  permission toggles also use current mode bits instead of cached listings.
- Paste recovers committed copy/move history and replacement backups when helper
  results are missing or unfinished, retaining the original identity snapshots.
- Helper recovery retains identities recorded at publication, so lost result or
  history metadata cannot authorize Undo to delete unrelated replacements.
- Rename and move Undo/Redo verify the owned entry before applying a transition,
  retaining retryable history when a pathname contains a replacement.
- Renaming a dangling symbolic link treats the link itself as the source;
  guarded history can rename it back without following the missing target.
- Rename no-op detection compares pathnames, so distinct hard links or symbolic
  links to one target are still treated as a destination collision.
- Case-only rename checks the link entry's identity without following its target,
  allowing dangling links while refusing a different link to the same file.
- Case-only renames use atomic no-replace moves for the scratch, final, and
  rollback steps, so a newly occupied pathname cannot be overwritten.
- Same-filesystem moves use the entry identity without reading its contents, so
  moving an unreadable file or a directory with unreadable children still works.
- Creating a hard link to an unreadable file now reports success without recording
  unsafe Undo history. Redo checks that it can snapshot the source before
  publishing the link, so a failed Redo can be retried after access is restored.
- Hard-link creation accepts dangling symbolic links as sources and links the
  symbolic-link entry itself on POSIX systems; Undo and Redo preserve that entry.
  Folder and link creation report dangling destination links as collisions.
- Permanent deletion refuses paths containing `.` or `..` components, preventing
  a crafted path from redirecting recursive deletion to a parent directory.
- Settings saves exclusively create their temporary file and atomically replace
  the destination through the host adapter. An occupied `.tmp` pathname is
  skipped, so a symbolic link there cannot redirect and truncate another file.
- New-file and new-folder default naming skips dangling symbolic-link entries
  instead of proposing a name that creation will immediately reject.
- Thumbnail generation writes to an exclusively created, identity-checked cache
  temp file and atomically publishes it. A symbolic link at the deterministic
  cache pathname is replaced without writing through to its target.
- Thumbnail-cache pruning refuses linked cache roots, so cleanup cannot follow
  a replaced cache directory and delete ordinary files from its link target.
- Open With parses desktop-entry `Exec` quoting and escapes as an argument vector,
  retains file-field position, expands standard metadata fields, and rejects
  malformed or unknown field codes instead of launching a broken command. A
  multi-selection launches once per target for `%f`/`%u`, while `%F`/`%U` launch
  once with every target; `%%` is also decoded in executable names.
- Open With now preflights the chosen executable and reports process-launch
  failures instead of claiming every palette selection executed successfully.
- Application discovery skips linked descendants and bounds recursive scanning,
  so symlink cycles or excessively deep XDG trees cannot hang the Open With picker.
- Application discovery applies XDG precedence by desktop-file ID. User-hidden
  entries mask system copies, while distinct applications with the same display
  name remain available in the Open With picker. Relative XDG base-directory
  values are ignored instead of being resolved against the process directory.
- Open With honors desktop-entry `TryExec`, `OnlyShowIn`, and `NotShowIn`, keeping
  unavailable and session-specific applications out of the picker. Visibility
  lists decode escaped separators, reject invalid escapes, and may coexist when
  they contain disjoint desktop names.
- Open With selects localized desktop-entry names and icons using the message
  locale fallback order, and decodes desktop string escapes before parsing Exec.
- Open With rejects desktop entries with invalid booleans, malformed lines or
  group headers, duplicate keys or groups, and localized values without their
  required base keys instead of accepting ambiguous application metadata.
- Copies preserve directory sticky bits while stripping setuid and setgid bits.
- Copy-based moves preserve file, directory, and symbolic link timestamps,
  including subsecond precision, across repeated Undo and Redo transitions.
- Creation Undo verifies filesystem identity and recursive directory revisions
  before removal, refusing replacements and user changes inside copied trees.
  Redo records fresh identity and tree snapshots for its new entries.
- Creation Undo also checks copied regular-file contents, including files inside
  copied directories, with SHA-256 alongside metadata. A same-size edit with
  its modification time restored keeps the file instead of silently deleting
  the user's changes. The copy worker hashes a standalone file as it writes it;
  later Undo verifies the published contents.
- History excludes entries whose filesystem identity could not be established;
  mixed batches retain their verifiable members without hiding older Undo actions.
- Staged writes fail before copying payload data when the destination filesystem
  cannot provide a reliable directory identity, rather than publishing an
  output that recovery cannot verify.
- Job transports also refuse to start when the temporary filesystem cannot
  provide birth-time identities; copyable nonce files cannot identify a
  recreated directory after inode reuse.
- Windows identity tokens use the complete 128-bit file ID so distinct ReFS
  entries cannot collapse to the same truncated 64-bit ID. The Linux
  no-birth-time simulation now lives behind a test-only API; inherited
  environment variables cannot disable identity checks in the application.
- Windows job leases now compare and record the complete 128-bit file ID as
  well. Older lease markers are recognized but cannot authorize cleanup,
  because their truncated IDs cannot prove which ReFS entry held the lease.
- Recursive copies preserve ordinary permission bits, including executable bits,
  before publication; move fallbacks use the same copy behavior.
- Empty Trash purges hidden payloads and their sidecars independently of the
  hidden-file display preference.
- A search that reaches its traversal, match, or content byte limit shows the
  results it found with a "search truncated" notice, instead of silently
  skipping possible matches or reporting no results.
- Failed move fallbacks remove published copies and restore replaced destinations;
  directory source removal commits atomically before recursive cleanup.
- Character input respects operation dialogs, and searches discard outcomes when
  their query, location, or settings have changed.
- Name and content searches skip unreadable directories and files and show
  what they found with a "search incomplete" notice; only a search root that
  cannot be read fails, keeping the previous listing.
- Info panes populate selected file details after keyboard selection and refresh.
- Duplicate and extraction batches retain one Undo entry, including partial
  failures, so another Undo cannot delete an unrelated replacement at an old path.
- Incoming drops cannot replace active operations or unresolved paste conflicts,
  preserving committed changes and their Undo history.
- Info panes cache empty metadata results and defer metadata reads during a
  pending refresh, keeping manual refreshes valid for unsupported file types.
- ZIP and 7z compression preserve directory entries, including nested empty
  folders and selections containing only directories.
- Compression fails when a selected source is missing, cannot be enumerated, or
  would collide with another archive entry, instead of reporting an incomplete
  archive as successful.
- Recent compression writes beside the first selected source; extraction writes
  beside each archive. Both retain Recent and avoid the process working directory.
- Trash, permanent deletion, restore, empty trash, Undo and Redo run in cancellable
  helpers. History checkpoints preserve completed actions and retry progress;
  failure reloads capture the final error before launching their refresh.
- Each window owns its folder size queue and helper. Input or closure in another
  window leaves that scan alone, and refreshes invalidate cached sizes and pending
  measurements so descendant changes are measured again.
- Successful background refreshes clear obsolete directory load errors while
  preserving file operation errors. Failed listings are retried even when the
  directory signature is unchanged.
- Recursive folder size scans run in cancellable helper processes, keeping
  directory enumeration and file metadata reads out of the UI thread.
- Closing one window stops its transfer, operation, refresh and watch helpers
  immediately, even when other windows remain open. Closed windows release native
  resources before further input dispatch instead of waiting for the last window.
- Duplicate from Recent creates each copy beside its source, including selections
  spanning several folders. Helper completion preserves the Recent listing and Undo.
- Undo and Redo finalize their error state before scheduling a directory reload,
  allowing background refreshes to apply in ordinary folders and Recent.
- Partial Redo verifies completed copies, links, moves, and renames before trusting
  their markers, recreating missing creations and keeping refused retries usable.
- Directory change scans, refresh reloads, and native watch registration run in
  helpers, keeping polling, paste completion, cancellation, and window cleanup
  responsive. Stale reads cannot replace a newer view or settings.
- Cross-filesystem moves and trash operations retain the complete destination
  when deleting the source fails partway.
- Replace aborts when trashing the original fails; it never falls back to
  permanent deletion.
- Cross-filesystem restores copy into a staging directory so failed restores
  can be retried without a partial original blocking them.
- Copy and move destinations are published without overwriting a file, folder,
  or symlink that appears after planning; incomplete copies stay in private staging.
- Trash metadata records symlink pathnames, and trash, delete, restore, and Undo
  also handle dangling links without touching their targets.
- Replace preserves a restorable backup even with native trash backends; failed
  rollback keeps its recovery path in Undo and reports the recovery error.
- Partial replacement Undo remembers completed reversals and restores, so retrying
  cannot delete or relocate an original that an earlier attempt restored.
- Publication journal failures do not misreport completed copies or moves, trigger
  another move fallback, or prevent normal completion from recording Undo.
- Live-window paste, drop, duplicate, compress, extract, and recursive searches
  run in helper processes. Cancellation stops stalled helpers after a grace period,
  and closing a window never waits for a worker task. Completed creations retain Undo.
- Content-search matches remain visible when their filenames do not contain the query.
- Development, release, and test manifests use the accessibility crate's current
  name, and release checks enforce dependency constraints and build-action parity.

### Added
- Content search: find files by what's inside them, not just their names. A scope
  chip on the filter bar switches between filtering the current folder by name,
  searching names in subfolders, and searching file contents; a Search Contents
  command does the same.
- Quick Look: press Space to preview the selected item (image or text) in a
  centered overlay.
- Color labels (tags): assign a color label to any item from a swatch picker;
  labeled items show a colored dot in the grid and can be grouped by label.
- Recent files: a Recent view lists recently opened files and folders, with a
  Clear Recent action.
- More keyboard navigation: Home/End jump to the first/last item, PageUp/PageDown
  page the selection, and Ctrl+plus / Ctrl+minus / Ctrl+0 zoom the font.
- Empty Trash: permanently clear every item in the trash in one action.
- Rubber-band (marquee) selection: drag a rectangle over empty space to select
  items; hold Ctrl/Shift to add to the current selection.
- Copy Path (Ctrl+Shift+C) copies the selected items' full paths to the system
  clipboard, and Open Containing Folder reveals a search result in its own
  directory.
- More keyboard shortcuts: New Folder (Ctrl+Shift+N), Toggle Favorite (Ctrl+B),
  Recursive Search (Ctrl+Shift+S), F5 to refresh, and Backspace to delete.
- Favorites: star any file or folder (Toggle Favorite) and reach it from the
  Favorites section of the side panel, marked with a ★. This replaces and
  generalizes the old folder-only bookmarks. Favorited items show a ★ in the
  grid, and the path bar has a star toggle (filled when the current folder is a
  favorite, empty otherwise) that adds/removes it on click.
- Multi-level undo and redo (Ctrl+Z / Ctrl+Shift+Z) — undo is no longer limited
  to a single step.
- Type-to-select: type a file's name in the grid to jump to it.
- Invert Selection (Ctrl+I) and Deselect All (Ctrl+Shift+A).
- A toolbar Up button (Alt+↑) to go to the parent folder.
- Drag-and-drop now uses the same conflict resolution (Replace/Skip/Rename) and
  progress/cancel as clipboard paste instead of silently renaming.
- Editable ownership (chown) in the info pane, alongside the permissions grid.
- Details columns can be reordered by dragging their headers.
- The new commands (Copy/Move to…, create link, open terminal) are on the
  right-click menu, and a details-header menu toggles columns and grouping.
- Copy to… / Move to…: pick a destination folder from the tree sidebar and copy
  or move the selection there, with the same conflict handling and progress as
  paste.
- Paste conflict resolution: pasting over an existing name prompts Replace / Skip
  / Rename (with Apply to all) instead of silently renaming, and long copies/
  moves show a progress bar with Cancel.
- Clickable breadcrumb path and a collapsible folder-tree sidebar.
- Details view: choose which columns to show (incl. new Created and Permissions
  columns), drag column separators to resize, and group items by type, date, or
  size.
- Editable permissions: a rwx grid in the info pane applies chmod (with undo);
  the info pane also shows a directory's recursive size.
- Bottom bar shows free disk space and a selection summary (count + total size).
- Open Terminal Here, and Create Symbolic/Hard Link for the selection.
- UI strings are now fully translated in ten locales (da, de, es, fi, fr, it, nb,
  nl, pt, sv).
- Synchronized multi-cursor rename: select multiple items and rename them all at
  once. Each gets its own inline field and caret; typing/backspace/arrows apply
  to every caret while a mouse click moves just one; Enter commits best-effort.
- Headless GPU display-layer test gate: `bin/files --live-smoke` renders the
  full GLFW + Vulkan path, reads the framebuffer back, and structurally analyses
  it (not-blank, populated bands, meaningful ink), with a PASS/FAIL/SKIP verdict
  and exit codes (0/1/77). CI runs it on Linux under Xvfb + Mesa lavapipe.
- Light color theme, selectable alongside the default dark and high-contrast.
- Close (×) buttons on every overlay panel (command palette, settings, info
  pane, root selector) that dismiss it like Escape.
- The bottom bar shows the number of hidden (dot-file) elements; clicking it
  toggles Show Hidden Files.
- Undo the most recent rename, move, or move-to-trash.
- Duplicate selected items into uniquely-named copies in the same directory.
- Show Hidden Files toggle command (persists the setting and reloads).
- New Folder: create a directory inline, mirroring create-file.
- Open With: pick an installed application (discovered from `.desktop` entries)
  via the command palette and launch the selection with it.
- View and restore trashed items: open the trash directory and restore the
  selection to its original location (freedesktop `.trashinfo` backends).
- Compress selected items into an archive from the right-click menu —
  "Compress Zip" and "Compress 7z" (built on zlib's `ZIP_Files` /
  `Seven_Zip_Deflate_Files`). The archive is named after the first selected
  item; directories are recursed.
- Extract selected `.zip`/`.7z` archives, each into its own new folder (built on
  zlib's `Extract_Archive_File_To_Directory`).
- Release management: a pin-free `alire.release.toml`, a `release_check`
  readiness tool (built on `project_tools`), and a documented release process.

### Changed
- Theme is chosen with a single selector (dark / light / high-contrast) instead
  of separate toggles; the live-smoke GPU gate also checks UI elements render at
  their layout coordinates.
- The item context menu is grouped with separators; Undo has a Ctrl+Z shortcut.
- UI refinements: larger toolbar icons, borderless disabled toolbar buttons,
  wider (untruncated) context menus, fully-padded tooltips, and tighter
  bottom-bar sort spacing. The main-grid hover highlight is suppressed while the
  context menu is open.
- Adopted `project_tools` in the application and tooling (existence checks,
  recursive delete, text reads); moved general-purpose tool helpers into
  `project_tools`.
- Replaced `check_all`'s brittle exact-string contract layer with robust,
  refactor-tolerant checks.

### Fixed
- Arrow-key navigation no longer reverses under descending sort (Up/Down always
  follow the displayed order).
- Renaming in large-icons view: the edit field spans the cell and the caret
  tracks the text, so names are editable.
- Numerous correctness fixes across the file-system, operations, controller,
  model, settings, events, rendering, Vulkan, fonts, accessibility, and
  platform subsystems (see git history).

## [0.1.0-dev] - 2026-06-24

This development snapshot focuses on a complete, testable Ada file-manager
vertical slice plus advanced feature depth.

### Added
- Startup path normalization and one window model per valid directory.
- Deterministic directory loading, metadata, sorting, filtering, and selection.
- View modes for small icons, large icons, and details.
- Central command registry with toolbar, bottom-bar, keyboard, and palette routes.
- Settings parsing, editing, saving, reset, and open-action lookup.
- Trash, permanent delete, rename, create-file, refresh, recursive search, and
  native drop-event queued drop-import operations.
- Vulkan rendering with textrender text, icon assets, live smoke diagnostics,
  and framebuffer readback hashing.
- Accessibility bridge export, high-contrast icon profile, and localized UI text.
- Desktop packaging metadata, AppStream metadata, application icon, and manifest.
- AUnit model, command, filesystem, rendering, runtime, and packaging coverage.

### Known limits
- Windows and macOS platform bodies need validation on those operating systems.

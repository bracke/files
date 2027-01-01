# Files Quick Start

`files` is an Ada desktop file explorer for local directories.

Run `bin/files` with no arguments to open the folders open when it last ended,
or your home directory the first time.
Run `bin/files PATH` to open a directory, or the parent directory of a file.
Multiple path arguments open multiple window models.

Common keyboard commands:

1. `Control+1` selects small icons.
2. `Control+2` selects large icons.
3. `Control+3` selects details.
4. `Control+4` toggles the information pane when an item is selected.
5. `Control+L` focuses the path input.
6. `Control+F` focuses the filter input.
7. `Control+Shift+F` shows the search bar: where to search, for what, and which
   type, age and size. Its Reset button clears the filter.
8. `Control+A` selects every visible item.
9. `Control+P` opens or closes the command palette.
10. `Delete` and `Backspace` move selected items to trash; with nothing selected
    they do nothing, as `Return` and `Space`.
11. `Shift+Delete` permanently deletes selected items through the advanced command.
12. `F2` toggles rename mode for the selected item.
13. `Return` commits focused text fields or opens the selected item.

The command palette exposes the same central command identifiers as toolbar,
bottom-bar, mouse, and keyboard routes.

## Recovery payloads

When an overwrite cannot use a trash backend that supports programmatic
restore, Files retains the previous destination beside it in a private
`.files-recovery-*` directory. These payloads normally disappear when their
Undo entry is used, cleared, or expires. After a crash, inspect and resolve any
remaining payload explicitly:

```sh
files --list-recoveries
files --list-recoveries DIRECTORY
files --recover DIRECTORY/.files-recovery-N/payload
files --discard-recovery DIRECTORY/.files-recovery-N/payload
```

The no-argument list uses the persistent application-data index; the directory
form scans only that directory. Listing prints the payload and its recorded
original path, separated by a tab, one payload per line. A control byte in
either path is printed escaped (`\t`, `\n`, `\r`, `\xHH`) and, outside
Windows, a backslash as `\\`, so a path stays on its line and in its field;
`--recover` and `--discard-recovery` accept a path in that printed form.
Recovery refuses to replace an existing
destination. Discard is permanent, requires an identity-bound Files ownership
record, and refuses directories containing unknown entries.

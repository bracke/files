with Files.Preference_Types;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Vectors;
with Ada.Strings.Hash;

with Files.File_Types;
with Files.Filter_Terms;
with Files.Icon_Themes;
with Files.Types;

--  The settings model and its file: loading, validation, saving, and the
--  settings pane's draft. Open actions and their placeholders live in
--  Files.Settings.Open_Actions, favorites, recents and labels in
--  Files.Settings.Path_References, the saved searches in
--  Files.Settings.Saved_Searches.
package Files.Settings is
   subtype UString is Files.Types.UString;
   package String_Vectors renames Files.Types.String_Vectors;

   --  What is kept about one path: its color label, its note, or both. One
   --  with neither is not stored: clearing the last of them removes it.
   --
   --  @field Path The item's full path.
   --  @field Label Its label; No_Label for one with a note alone.
   --  @field Note What was written about it, on one line; "" for nothing.
   type Path_Label is record
      Path  : UString;
      Label : Files.Preference_Types.Color_Label := Files.Preference_Types.No_Label;
      Note  : UString;
   end record;

   package Path_Label_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Path_Label);

   --  How long something stays in the trash, in days; 0 is for ever.
   subtype Trash_Age is Natural range 0 .. 3_650;

   --  A search kept under a name: what it asks for, not what it found.
   --
   --  @field Name What it is called; no two have one name.
   --  @field Folder The folder it searches, wherever it is started.
   --  @field Words What was typed in the filter field.
   --  @field Choice What was chosen in the search bar.
   --  @field Sorted Whether it says how its results are sorted; one saved by
   --    a version before it did does not, and leaves the sorting alone.
   --  @field Sort What they are sorted by.
   --  @field Ascending Whether they are sorted ascending.
   type Saved_Search is record
      Name      : UString;
      Folder    : UString;
      Words     : UString;
      Choice    : Files.Filter_Terms.Choices;
      Sorted    : Boolean := False;
      Sort      : Files.Types.Sort_Field := Files.Types.Sort_Name;
      Ascending : Boolean := True;
   end record;

   package Saved_Search_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Saved_Search);

   --  A command of the user's own, run on the selected items.
   --
   --  @field Name What the menu calls it; no two have one name.
   --  @field Line The program and its arguments, as a desktop entry's Exec
   --    has them: %f for an item, %F for all of them, which go last when
   --    neither is named.
   type Own_Command is record
      Name : UString;
      Line : UString;
   end record;

   package Own_Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Own_Command);

   --  One persisted keyboard-shortcut override. Command is a stable command
   --  identifier (as produced by Files.Commands.Identifier). Combo is the
   --  shortcut text (as produced by Files.Commands.Shortcut_Text), or an empty
   --  string to record an explicit unbind that suppresses the built-in default.
   type Shortcut_Override is record
      Command : UString;
      Combo   : UString;
   end record;

   package Shortcut_Override_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Shortcut_Override);

   --  Whether Command is bound differently in two override lists: the
   --  entries each holds for it, in order, differ. Shortcuts merge per
   --  command by this one rule (Settings.Drafts.Refresh_Draft,
   --  Commands.Keymap_Settings.Rebind_Edits).
   --
   --  @param Before One override list.
   --  @param After The other.
   --  @param Command Stable command identifier.
   --  @return True when Command's entries differ.
   function Command_Rebound
     (Before, After : Shortcut_Override_Vectors.Vector;
      Command       : UString)
      return Boolean;

   --  Maximum number of recently-opened paths retained. The recent list is a
   --  most-recent-first, deduplicated, capped ring: opening a new item drops the
   --  oldest entry once this bound is reached.
   Max_Recent_Items : constant := 50;

   --  The extension and icon maps' type, from the classification the
   --  filesystem layer takes (Files.File_Types).
   package String_Maps renames Files.File_Types.String_Maps;

   type Open_Action is record
      Executable : UString;
      Arguments  : String_Vectors.Vector;
      Use_Shell  : Boolean := False;
      --  Where a detached launch starts the program (a desktop entry's
      --  Path=); "" for this process's own directory. Never saved.
      Working_Directory : UString;
   end record;

   package Action_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Open_Action,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  Selectable color theme. Theme_Dark is the default. The chosen value maps
   --  directly onto the renderer's palette (Guikit.Draw.Theme_Kind).
   type Theme_Choice is (Theme_Dark, Theme_Light, Theme_High_Contrast);

   --  The colours text shown in Quick Look is drawn in: the colour theme's
   --  own, or a scheme with a page of its own (Guikit.Draw.Syntax_Theme).
   type Syntax_Theme_Choice is
     (Same_As_Theme, Solarized_Dark, Solarized_Light, Monokai, Github_Dark, Github_Light);

   --  The items' size in a view, icons and text (Files.Rendering's
   --  Item_Line_Height), in percent of the view's own (Ctrl + wheel;
   --  Guikit.Item_Grid.Cell_Metrics_For holds a zoom to the same range).
   Min_Icon_Zoom     : constant := 50;
   Max_Icon_Zoom     : constant := 300;
   Default_Icon_Zoom : constant := 100;
   --  How much one wheel notch zooms the icons by, in percent.
   Icon_Zoom_Step    : constant := 10;
   subtype Icon_Zoom_Percent is Positive range Min_Icon_Zoom .. Max_Icon_Zoom;
   --  Each view's icon zoom, kept apart as a file manager keeps them.
   type Icon_Zooms is array (Files.Preference_Types.View_Mode) of Icon_Zoom_Percent;

   --  What the settings keep about paths; see Files.Settings.Path_References.
   type Path_Store is private;

   type Settings_Model is record
      Extension_Filetypes    : String_Maps.Map;
      Icon_Mappings          : String_Maps.Map;
      Open_Actions           : Action_Maps.Map;
      Default_View           : Files.Preference_Types.View_Mode := Files.Preference_Types.Small_Icons;
      Show_Hidden_Files      : Boolean := False;
      Show_File_Extensions   : Boolean := True;
      Show_Used_Space        : Boolean := False;
      --  When True the free-space status field shows a graphical used/free bar,
      --  taking precedence over Show_Used_Space (free -> used -> bar cycle).
      Show_Space_Bar         : Boolean := False;
      --  When True the field shows the size of everything listed, and each
      --  folder in the small icons and details views shows its full size
      --  (all it holds) where it otherwise shows none; takes precedence
      --  over both flags above (free -> used -> bar -> totals cycle).
      Show_Item_Totals       : Boolean := False;
      Sort_Field_Value       : Files.Types.Sort_Field := Files.Types.Sort_Name;
      Sort_Ascending         : Boolean := True;
      --  Selected color theme applied to the rendering palette.
      Theme                  : Theme_Choice := Theme_Dark;
      --  The colours of the text Quick Look shows.
      Syntax_Theme           : Syntax_Theme_Choice := Same_As_Theme;
      Icon_Theme             : Files.Icon_Themes.Icon_Theme := Files.Icon_Themes.Basic;
      Font_Pixel_Size        : Positive := 16;
      --  How many days what is in the trash stays there, before it is deleted
      --  for good; 0 keeps it until the trash is emptied.
      Trash_Days             : Trash_Age := 0;
      Icon_Zoom              : Icon_Zooms := [others => Default_Icon_Zoom];
      --  The font file text is drawn with; empty for the one files finds
      --  itself (Files.Fonts.Default_Font_Path).
      Font_Path              : UString;
      --  Global UI state remembered across launches. Window_Width / Height
      --  default to 0 meaning "use platform default". Info_Pane_Open mirrors
      --  the runtime toggle so it persists between sessions.
      Window_Width           : Natural := 0;
      Window_Height          : Natural := 0;
      Info_Pane_Open         : Boolean := False;
      --  Favorites, recently opened paths and color labels: reached only
      --  through Files.Settings.Path_References, which keeps their rules
      --  (validity, no repeats, the recent cap).
      Paths                  : Path_Store;
      --  When True (the default) and no per-filetype open action matches, fall
      --  back to the host system's default opener (xdg-open on Linux, open on
      --  macOS, cmd /c start on Windows). Set to False to force explicit
      --  per-type configuration.
      Use_System_Default_Opener : Boolean := True;
      --  A paste's and a drop's copies are read back from the disk and compared.
      Check_Copies           : Boolean := False;
      --  Detail-view column customization. Column_Visible toggles individual
      --  columns (the name column is always shown), Column_Widths overrides the
      --  proportional default width per column (zero keeps the default; a
      --  width is in reference units, pixels at
      --  Guikit.Layout.Reference_Line_Height, scaled with the line height when
      --  drawn), and Group_By selects the optional non-selectable grouping bands.
      Column_Visible         : Files.Preference_Types.Detail_Column_Visibility :=
        Files.Preference_Types.Default_Detail_Column_Visibility;
      Column_Widths          : Files.Preference_Types.Detail_Column_Widths :=
        Files.Preference_Types.Default_Detail_Column_Widths;
      --  Persisted left-to-right order of the detail columns (a permutation with
      --  the mandatory name column pinned first). Every layout path iterates the
      --  visible columns in this order.
      Column_Order           : Files.Preference_Types.Detail_Column_Order :=
        Files.Preference_Types.Default_Detail_Column_Order;
      Group_By               : Files.Preference_Types.Group_Mode := Files.Preference_Types.No_Grouping;
      --  Persisted keyboard-shortcut overrides, one entry per rebound or
      --  explicitly-unbound command. Empty by default so an untouched keymap
      --  leaves every built-in shortcut in force. Serialized as the
      --  [shortcuts] section and applied to Files.Commands at startup.
      Shortcut_Overrides     : Shortcut_Override_Vectors.Vector;
      --  The searches kept under a name, in the order they were saved:
      --  changed through Files.Settings.Saved_Searches, which keeps their
      --  names apart. Serialized as the [searches] section.
      Searches               : Saved_Search_Vectors.Vector;
      --  The user's own commands, in the order they were added: changed
      --  through Files.Settings.Own_Commands. Serialized as [commands].
      Commands               : Own_Command_Vectors.Vector;
      --  Session state, never written to the file: True when the settings
      --  file exists but could not be loaded, so the session runs on defaults
      --  and must not overwrite it. Changes then apply in memory and every
      --  save reports error.settings.not_persisted. An empty settings path,
      --  by contrast, asks for no persistence at all (tests, smoke runs).
      Persistence_Refused    : Boolean := False;
   end record;

   --  Whether two settings say the same thing, leaving out session state
   --  (Persistence_Refused) that never travels in a file or a job request:
   --  what a job's settings must equal for its result to apply.
   --
   --  @param Left First settings.
   --  @param Right Second settings.
   --  @return True when every persisted setting is equal.
   function Same_Content (Left, Right : Settings_Model) return Boolean is
     (if Left.Persistence_Refused = Right.Persistence_Refused
      then Left = Right
      else (Left with delta Persistence_Refused => Right.Persistence_Refused) = Right);

   --  The listing policy (hidden entries, sort field and direction) the
   --  settings ask a directory load for.
   --
   --  @param Settings Settings model to read.
   --  @return The listing options Settings selects.
   function Listing_Options_Of
     (Settings : Settings_Model)
      return Files.Types.Listing_Options;

   --  Whether two settings list a folder the same way: the listing options,
   --  and the filetype and icon maps every listed item is classified by; for
   --  the recent view also the recent paths it lists. A job's listing stays
   --  valid across any other change (a zoom, a column width, a label, a
   --  recent path when the view is a folder).
   --
   --  @param Left First settings.
   --  @param Right Second settings.
   --  @param Recent_View Whether the listing is the recent view.
   --  @return True when a listing made under Left matches one under Right.
   function Same_Listing
     (Left, Right : Settings_Model;
      Recent_View : Boolean)
      return Boolean;

   type Settings_Parse_Result is record
      Success   : Boolean := True;
      Settings  : Settings_Model;
      Error_Key : UString;
   end record;

   type Settings_Write_Result is record
      Success   : Boolean := True;
      Durable   : Boolean := True;
      Path      : UString;
      Error_Key : UString;
   end record;

   --  The scalar (single key = value) settings of the [settings] section, in
   --  the order To_Text writes them. Each literal has one row in the descriptor
   --  table in the package body (its file key, the error key for a rejected
   --  value, whether the value is quoted, whether the settings pane edits it,
   --  and whether it is written only when it differs from the default) and one
   --  arm in each of the Scalar_Text and Set_Scalar case statements. Parse,
   --  To_Text, Make_Draft, Apply_Draft and the draft validation text all
   --  iterate this type, so adding a scalar setting means adding a literal, a
   --  table row and the two arms -- the compiler insists on the arms.
   type Scalar_Setting is
     (Default_View_Mode_Setting,
      Show_Hidden_Files_Setting,
      Show_File_Extensions_Setting,
      Show_Used_Space_Setting,
      Show_Space_Bar_Setting,
      Show_Item_Totals_Setting,
      Sort_Field_Setting,
      Sort_Ascending_Setting,
      Theme_Setting,
      Syntax_Theme_Setting,
      Icon_Theme_Setting,
      Font_Choice_Setting,
      Font_Pixel_Size_Setting,
      Info_Pane_Open_Setting,
      Use_System_Default_Opener_Setting,
      Check_Copies_Setting,
      Trash_Days_Setting,
      Group_By_Setting,
      Detail_Column_Order_Setting,
      Detail_Column_Modified_Setting,
      Detail_Column_Width_Modified_Setting,
      Detail_Column_Size_Setting,
      Detail_Column_Width_Size_Setting,
      Detail_Column_Filetype_Setting,
      Detail_Column_Width_Filetype_Setting,
      Detail_Column_Created_Setting,
      Detail_Column_Width_Created_Setting,
      Detail_Column_Permissions_Setting,
      Detail_Column_Width_Permissions_Setting,
      Detail_Column_Dimensions_Setting,
      Detail_Column_Width_Dimensions_Setting,
      Detail_Column_Length_Setting,
      Detail_Column_Width_Length_Setting,
      Detail_Column_Artist_Setting,
      Detail_Column_Width_Artist_Setting,
      Detail_Column_Taken_Setting,
      Detail_Column_Width_Taken_Setting,
      Icon_Zoom_Small_Icons_Setting,
      Icon_Zoom_Large_Icons_Setting,
      Icon_Zoom_Details_Setting,
      Window_Width_Setting,
      Window_Height_Setting);

   --  Editable text for each scalar setting, as the settings file spells it
   --  (the icon theme unquoted). Only the slots for which Is_Pane_Setting holds
   --  are used: Make_Draft leaves the others empty and Apply_Draft keeps the
   --  base model's values for them.
   type Scalar_Texts is array (Scalar_Setting) of UString;

   --  The settings pane's three key/value mapping editors.
   type Mapping_Kind is (Filetype_Mapping, Icon_Mapping, Open_Action_Mapping);

   --  One mapping editor: its rows (a key and a value vector, aligned), the
   --  selected row (one-based, 0 when there is none) and that row's pending
   --  key/value edit.
   type Mapping_Editor is record
      Key    : UString;
      Value  : UString;
      Keys   : String_Vectors.Vector;
      Values : String_Vectors.Vector;
      Index  : Natural := 0;
   end record;

   type Mapping_Editors is array (Mapping_Kind) of Mapping_Editor;

   --  The settings pane's editable copy of the settings: the pane-edited
   --  scalar settings as text, plus the three mapping editors. Valid and
   --  Error_Key carry the last validation outcome.
   type Settings_Draft is record
      --  The pane-edited scalar settings, indexed by setting.
      Scalars                : Scalar_Texts;
      Mappings               : Mapping_Editors;
      --  The shortcuts as the pane has them: the settings' [shortcuts]
      --  section, edited here and put in force only once a save of the
      --  draft is accepted.
      Shortcut_Overrides     : Shortcut_Override_Vectors.Vector;
      Error_Key              : UString;
      Valid                  : Boolean := True;
   end record;

   --  Font pixel-size bounds and default shared by every font-size adjustment
   --  path (the settings window's field and stepper).
   Min_Font_Pixel_Size     : constant Positive := 10;
   Max_Font_Pixel_Size     : constant Positive := 32;
   Default_Font_Pixel_Size : constant Positive := 16;

   --  Bounds a persisted window_width / window_height is clamped into on load,
   --  so a hand-edited settings file cannot ask the platform for a degenerate
   --  or absurdly large surface. Zero stays "use the platform default".
   Min_Window_Dimension : constant Positive := 200;
   Max_Window_Dimension : constant Positive := 16_384;

   --  The settings file's token for each choice: the persisted format, and the
   --  one place it is spelled. Set_Scalar reads a value back through these and
   --  the settings pane offers them as its choices.
   --
   --  @param Mode View mode to name.
   --  @return Its settings-file token.
   function View_Mode_Name (Mode : Files.Preference_Types.View_Mode) return String;

   --  @param Field Sort field to name.
   --  @return Its settings-file token.
   function Sort_Field_Name (Field : Files.Types.Sort_Field) return String;

   --  @param Value Theme to name.
   --  @return Its settings-file token.
   function Theme_Name (Value : Theme_Choice) return String;

   --  @param Value Syntax theme to name.
   --  @return Its settings-file token.
   function Syntax_Theme_Name (Value : Syntax_Theme_Choice) return String;

   --  @param Value Grouping mode to name.
   --  @return Its settings-file token.
   function Group_Mode_Name (Value : Files.Preference_Types.Group_Mode) return String;

   --  @param Zoom An icon zoom in percent, perhaps out of range.
   --  @return Zoom held to Min_Icon_Zoom .. Max_Icon_Zoom.
   function Clamp_Icon_Zoom (Zoom : Integer) return Icon_Zoom_Percent is
     (Icon_Zoom_Percent (Integer'Max (Min_Icon_Zoom, Integer'Min (Max_Icon_Zoom, Zoom))));

   --  Return the built-in settings model used when no settings file exists.
   --
   --  @return Default settings model.
   function Default_Settings return Settings_Model;

   --  Return Settings with the visibility of a detail column toggled. The name
   --  column is always visible, so a request to toggle it returns Settings
   --  unchanged.
   --
   --  @param Settings Settings model to update.
   --  @param Column Detail column to toggle.
   --  @return Updated settings model.
   function Toggle_Column
     (Settings : Settings_Model;
      Column   : Files.Preference_Types.Detail_Column)
      return Settings_Model;

   --  Return Settings with a detail column's persisted width set to Width,
   --  clamped up to the minimum column width. A width of zero clears the
   --  customization so the layout falls back to its proportional default.
   --
   --  @param Settings Settings model to update.
   --  @param Column Detail column to resize.
   --  @param Width Requested width in reference units (pixels at
   --  Guikit.Layout.Reference_Line_Height), or zero to reset to the default.
   --  @return Updated settings model.
   function With_Column_Width
     (Settings : Settings_Model;
      Column   : Files.Preference_Types.Detail_Column;
      Width    : Natural)
      return Settings_Model;

   --  Return Settings with Column moved so it occupies slot To_Index in the
   --  detail column order. Delegates to Files.Preference_Types.Move_Column, so the name
   --  column stays pinned to the first slot and a no-op move returns Settings
   --  unchanged. Per-column widths and visibility are unaffected: they follow
   --  their column, not its position.
   --
   --  @param Settings Settings model to update.
   --  @param Column Detail column to move.
   --  @param To_Index Target one-based slot for Column.
   --  @return Updated settings model.
   function With_Column_Order
     (Settings : Settings_Model;
      Column   : Files.Preference_Types.Detail_Column;
      To_Index : Files.Preference_Types.Detail_Column_Index)
      return Settings_Model;

   --  Return Settings with Group_By advanced to the next grouping mode, cycling
   --  back to No_Grouping after the final band.
   --
   --  @param Settings Settings model to update.
   --  @return Updated settings model.
   function Cycle_Group_By
     (Settings : Settings_Model)
      return Settings_Model;

   --  Return Settings with Theme advanced to the next colour theme, cycling
   --  back to Theme_Dark after Theme_High_Contrast.
   --
   --  @param Settings Settings model to update.
   --  @return Updated settings model.
   function Cycle_Theme
     (Settings : Settings_Model)
      return Settings_Model;

   --  Parse settings text into a settings model.
   --
   --  @param Text Settings file content.
   --  @return Parsed settings or a deterministic diagnostic key.
   function Parse
     (Text : String)
      return Settings_Parse_Result;

   --  Serialize a settings model to settings-file text.
   --
   --  @param Settings Settings model to serialize.
   --  @return Settings file content.
   function To_Text
     (Settings : Settings_Model)
      return String;

   --  The classification Settings maps items by: the two maps the
   --  filesystem layer's listings and searches take instead of the settings.
   --
   --  @param Settings Settings holding the extension and icon maps.
   --  @return A copy of those two maps.
   function Classification_Of (Settings : Settings_Model) return Files.File_Types.Classification is
     ((Extension_Filetypes => Settings.Extension_Filetypes, Icon_Mappings => Settings.Icon_Mappings));

private

   --  Whether Settings, once written, would load again: Parse bounds the file
   --  (size and entry count) against hostile input, so an edit that grows it
   --  past those bounds -- thousands of labels -- must be refused, not saved.
   --
   --  @param Settings Settings model to check.
   --  @return True when To_Text (Settings) parses successfully.
   function Loadable (Settings : Settings_Model) return Boolean;

   type Path_Store is record
      --  Favorite item and folder paths, in the order they were starred.
      Favorites : String_Vectors.Vector;
      --  Recently-opened item and folder paths, most-recent-first, capped at
      --  Max_Recent_Items; persisted as the [recent] section.
      Recent    : String_Vectors.Vector;
      --  Per-path color labels and notes: each entry maps a full item or
      --  folder path to one of the seven swatch colors, to a note or to both.
      Labels    : Path_Label_Vectors.Vector;
      --  Which write the favorites and labels are the result of (Restamp):
      --  two stores with the same stamp hold the same favorites and labels,
      --  so the per-frame check that a snapshot still shows them is a number
      --  comparison. Zero is the empty store no write has touched. Not part
      --  of what the settings say ("=" below leaves it out).
      Stamp     : Natural := 0;
   end record;

   --  The favorites, recent paths and labels; not the stamp.
   --
   --  @param Left First store.
   --  @param Right Second store.
   --  @return True when both hold the same paths and labels.
   function "=" (Left, Right : Path_Store) return Boolean is
     (String_Vectors."=" (Left.Favorites, Right.Favorites)
      and then String_Vectors."=" (Left.Recent, Right.Recent)
      and then Path_Label_Vectors."=" (Left.Labels, Right.Labels));

   --  Give Store a stamp no other write in this process has had: every
   --  change to its favorites or labels ends with this (Path_References,
   --  Storage's merge).
   --
   --  @param Store Store just written.
   procedure Restamp (Store : in out Path_Store);

   --  Whether Path can be stored: not empty, and without a NUL or a line
   --  break, which the line-oriented settings file cannot round-trip.
   --
   --  @param Path Path to test.
   --  @return True when Path can be persisted.
   function Persistent_Path_Is_Valid (Path : String) return Boolean;

   --  Return the settings-file key of a scalar setting.
   --
   --  @param Setting Scalar setting to name.
   --  @return The key written before " = " in the [settings] section.
   function Scalar_Key (Setting : Scalar_Setting) return String;

   --  Whether the settings pane edits Setting, so that it has a draft slot.
   --
   --  @param Setting Scalar setting to test.
   --  @return True when Make_Draft fills and Apply_Draft applies Setting.
   function Is_Pane_Setting (Setting : Scalar_Setting) return Boolean;

   --  Return the value of one scalar setting as settings-file text, before any
   --  quoting (the icon theme is returned bare).
   --
   --  @param Settings Settings model to read.
   --  @param Setting Scalar setting to read.
   --  @return The canonical value text, which Set_Scalar accepts.
   function Scalar_Text
     (Settings : Settings_Model;
      Setting  : Scalar_Setting)
      return String;

   --  Parse Text as the value of one scalar setting and store it in Settings,
   --  applying that setting's validation and clamping exactly as Parse does.
   --  A rejected value leaves the setting unchanged (a rejected column order
   --  resets it to the default order).
   --
   --  @param Settings Settings model updated in place.
   --  @param Setting Scalar setting to set.
   --  @param Text Unquoted value text.
   --  @param Error_Key Empty when Text was accepted, otherwise the diagnostic key.
   procedure Set_Scalar
     (Settings  : in out Settings_Model;
      Setting   : Scalar_Setting;
      Text      : String;
      Error_Key : out UString);

   --  Add or replace an extension-to-filetype mapping.
   --
   --  @param Settings Settings model to update.
   --  @param Extension File extension with or without a leading dot.
   --  @param Filetype Filetype identifier.
   procedure Add_Extension_Mapping
     (Settings  : in out Settings_Model;
      Extension : String;
      Filetype  : String);

   --  Add or replace a filetype icon mapping.
   --
   --  @param Settings Settings model to update.
   --  @param Filetype Filetype identifier.
   --  @param Icon Icon identifier.
   procedure Add_Icon_Mapping
     (Settings : in out Settings_Model;
      Filetype : String;
      Icon     : String);

   --  Add or replace an open action token.
   --
   --  @param Settings Settings model to update.
   --  @param Token Filetype token, optionally including normalized modifiers.
   --  @param Action Open action to associate with Token.
   procedure Add_Open_Action
     (Settings : in out Settings_Model;
      Token    : String;
      Action   : Open_Action);

   --  Return the default settings file content for first-run creation.
   --
   --  @return Default settings file text.
   function Default_Settings_Text return String;

   --  The most bytes a settings text may hold; Parse and the file reads
   --  (Files.Settings.Storage) both refuse more.
   Max_Settings_Text_Bytes : constant Natural := 1 * 1024 * 1024;

   --  @param Text Text to scan.
   --  @return True when Text holds a line feed or carriage return.
   function Contains_Line_Break (Text : String) return Boolean;

   --  Whether the mapping row at Index has neither key nor value.
   --
   --  @param Keys Row keys.
   --  @param Values Row values, aligned with Keys.
   --  @param Index Row to test.
   --  @return True when both the key and the value are blank.
   function Blank_Row
     (Keys   : String_Vectors.Vector;
      Values : String_Vectors.Vector;
      Index  : Positive)
      return Boolean;

   --  @param Text Mapping key text.
   --  @return True when Text can be written as a mapping key.
   function Mapping_Key_Is_Valid (Text : String) return Boolean;

   --  @param Text Mapping value text.
   --  @return True when Text, trimmed, can be written as a mapping value.
   function Mapping_Value_Is_Valid (Text : String) return Boolean;

   --  @param Text Open-action command as written in the settings file.
   --  @return The parsed action.
   function Parse_Action (Text : String) return Open_Action;

   --  @param Setting Scalar setting to write.
   --  @param Value Its unquoted value text.
   --  @return The settings-file line for Setting.
   function Scalar_Line (Setting : Scalar_Setting; Value : String) return String;

   --  @param Action Open action to write.
   --  @return Its settings-file command text, which Parse_Action reads back.
   function Action_Text (Action : Open_Action) return String;

   --  @param Value Text to quote.
   --  @return Value quoted as a settings-file token.
   function Action_Token_Text (Value : String) return String;

   --  The sections of a settings file.
   type Settings_Section is
     (No_Section,
      Filetypes_Section,
      Icons_Section,
      Open_Actions_Section,
      Bookmarks_Section,
      Labels_Section,
      Notes_Section,
      Recent_Section,
      Shortcuts_Section,
      Searches_Section,
      Commands_Section,
      Settings_Section_Name);

   --  The sections a "[name]" header line can open.
   subtype Named_Section is Settings_Section range Filetypes_Section .. Settings_Section_Name;

   --  The header name of each section, as Parse matches it (lower-cased)
   --  and the writers (To_Text, the draft's text) write it.
   --
   --  @param Section A named section.
   --  @return Its name, without brackets.
   function Section_Name (Section : Named_Section) return String is
     (case Section is
         when Filetypes_Section     => "filetypes",
         when Icons_Section         => "icons",
         when Open_Actions_Section  => "open-actions",
         when Bookmarks_Section     => "bookmarks",
         when Labels_Section        => "labels",
         when Notes_Section         => "notes",
         when Recent_Section        => "recent",
         when Shortcuts_Section     => "shortcuts",
         when Searches_Section      => "searches",
         when Commands_Section      => "commands",
         when Settings_Section_Name => "settings");

   --  @param Section A named section.
   --  @return The line that opens it: "[name]".
   function Section_Header (Section : Named_Section) return String is ("[" & Section_Name (Section) & "]");

   --  The sections whose entries are a list under one key.
   subtype List_Section is Settings_Section range Bookmarks_Section .. Commands_Section;

   --  The key every entry of a list section is written under and read by.
   --
   --  @param Section A list section.
   --  @return Its entries' key.
   function Entry_Key (Section : List_Section) return String is
     (case Section is
         when Bookmarks_Section => "bookmark",
         when Labels_Section    => "label",
         when Notes_Section     => "note",
         when Recent_Section    => "recent",
         when Shortcuts_Section => "shortcut",
         when Searches_Section  => "search",
         when Commands_Section  => "command");

   --  Whether Item can be stored: it has a name and a folder, and none of
   --  its texts holds a NUL or a line break.
   --
   --  @param Item Search to test.
   --  @return True when it can be persisted.
   function Saved_Search_Is_Valid (Item : Saved_Search) return Boolean;

   --  A saved search as its entry's text: name, folder, words, place, what
   --  is searched, type, age, size, how the words are read and, when it says
   --  so, the sort field and direction, a '|' between each, a '|' or '%' in the first three written %7C and %25.
   --
   --  @param Item Search to write.
   --  @return Its text, which Read_Search reads back.
   function Search_Text (Item : Saved_Search) return String;

   --  Read a saved search's entry text.
   --
   --  @param Text The text (Search_Text).
   --  @param Item The search; unset when the text is none.
   --  @return False for a text that is no search files can store.
   function Read_Search (Text : String; Item : out Saved_Search) return Boolean;

   --  The most bytes a note may have.
   Max_Note_Bytes : constant := 1_000;

   --  Whether Text can be kept as a note: not empty or too long, and on one
   --  line.
   --
   --  @param Text The note.
   --  @return True when it can be persisted.
   function Note_Is_Valid (Text : String) return Boolean;

   --  Two texts as one entry's: Head, a '|' or '%' in it written %7C and
   --  %25, a '|', then Tail as it is. A note and its path, and an own
   --  command's name and line, are written so.
   --
   --  @param Head The first text.
   --  @param Tail The second.
   --  @return The entry, which Read_Headed reads back.
   function Headed_Text (Head, Tail : String) return String;

   --  Read an entry of two texts.
   --
   --  @param Text The entry (Headed_Text).
   --  @param Head The first text.
   --  @param Tail The second.
   --  @return False when either is missing.
   function Read_Headed (Text : String; Head, Tail : out UString) return Boolean;

   --  Sort Keys in ascending byte order.
   --  @param Keys Keys to sort in place.
   procedure Sort (Keys : in out String_Vectors.Vector);

   --  Whether the settings pane shows a scalar setting, and whether a draft
   --  must write it.
   type Pane_Slot is (Not_In_Pane, Pane_Required, Pane_Optional);

   --  @param Setting Scalar setting.
   --  @return Its place in the settings pane.
   function Pane_Slot_Of (Setting : Scalar_Setting) return Pane_Slot;

end Files.Settings;

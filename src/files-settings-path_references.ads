with Files.Text_Case;
with Files.Types;
with Files.Preference_Types;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;

private with Hostkit.Host;

--  What the settings keep about paths: favorites, recently opened items and
--  color labels, an index of them for callers that ask about many paths,
--  and how they follow an item that is moved or removed.
--
--  On Windows, whose volumes fold names, a stored path is matched without
--  regard to case: C:\Users\Me\Notes and c:\users\me\notes are one entry,
--  however the folder was typed or a setting written. On macOS a path is
--  matched so where its volume folds names (Hostkit.Fs.Folds_Name_Case:
--  APFS and HFS+ as formatted by default), and exactly on a volume formatted
--  case-sensitive.
package Files.Settings.Path_References is

   --  Report whether Path is currently stored in the favorites list.
   --
   --  @param Settings Settings model to query.
   --  @param Path Full item or folder path to test.
   --  @return True when Path is a stored favorite, False otherwise.
   function Is_Favorite
     (Settings : Settings_Model;
      Path     : String)
      return Boolean;

   --  Return the favorites in the order they were starred. Every way in
   --  (Parse, Toggle_Favorite_Path) refuses a path Persistent_Path_Is_Valid
   --  rejects, so each entry is one Is_Favorite answers for.
   --
   --  @param Settings Settings model to query.
   --  @return The favorite paths.
   function Favorite_Paths
     (Settings : Settings_Model)
      return String_Vectors.Vector;

   --  Return the color labels, one entry per labelled path.
   --
   --  @param Settings Settings model to query.
   --  @return The path labels.
   function Path_Labels
     (Settings : Settings_Model)
      return Path_Label_Vectors.Vector;

   --  Whether Settings holds exactly Favorites, compared in place (no copy):
   --  for checks made on every frame.
   --
   --  @param Settings Settings model to query.
   --  @param Favorites Favorite paths to compare with.
   --  @return True when the favorites equal Favorites, in order.
   function Same_Favorites
     (Settings  : Settings_Model;
      Favorites : String_Vectors.Vector)
      return Boolean;

   --  Whether Settings holds exactly Labels, compared in place (no copy).
   --
   --  @param Settings Settings model to query.
   --  @param Labels Path labels to compare with.
   --  @return True when the labels equal Labels, in order.
   function Same_Labels
     (Settings : Settings_Model;
      Labels   : Path_Label_Vectors.Vector)
      return Boolean;

   --  Which write the favorites and labels came from: equal stamps mean
   --  equal favorites and labels (a different stamp may still hold the same
   --  ones). Zero for settings whose favorites and labels no write touched.
   --
   --  @param Settings Settings model to query.
   --  @return The stamp of the last write to its favorites or labels.
   function Path_Stamp (Settings : Settings_Model) return Natural;

   --  Toggle Path in the favorites list, adding it when absent and removing
   --  it when present. An invalid path is ignored.
   --
   --  @param Settings Settings model updated in place.
   --  @param Path Full item or folder path to add or remove.
   procedure Toggle_Favorite_Path
     (Settings : in out Settings_Model;
      Path     : String);

   --  Settings with the selected Paths' favorites toggled as one: a single
   --  path flips; several are all starred unless every one already is, then
   --  all are unstarred -- one invocation reliably stars a whole (even mixed)
   --  selection, the next unstars it. Empty paths are ignored; no paths
   --  changes nothing.
   --
   --  @param Settings Settings model to start from.
   --  @param Paths Full paths of the selected items.
   --  @return Settings with the favorites toggled.
   function Toggled_Favorites
     (Settings : Settings_Model;
      Paths    : String_Vectors.Vector)
      return Settings_Model;

   --  Return the recently-opened paths, most-recent-first. The list is capped at
   --  Max_Recent_Items and never contains duplicates or the empty path.
   --
   --  @param Settings Settings model to query.
   --  @return Ordered recent paths, freshest first.
   function Recent_Paths
     (Settings : Settings_Model)
      return String_Vectors.Vector;

   --  The folders used last, freshest first, without repeats: a recent
   --  folder as itself, a recent file as the folder holding it, one gone
   --  from the disk left out. What the program's icon offers.
   --
   --  @param Settings Settings model to query.
   --  @param Count How many at most.
   --  @return The folders.
   function Recent_Folders
     (Settings : Settings_Model;
      Count    : Natural)
      return String_Vectors.Vector;

   --  Record Path as the most recently opened item: move it to the front,
   --  removing any earlier occurrence, and drop the oldest entries once the list
   --  exceeds Max_Recent_Items. The empty path is ignored. Records both files and
   --  folders.
   --
   --  @param Settings Settings model updated in place.
   --  @param Path Full item or folder path that was just opened.
   procedure Note_Recent
     (Settings : in out Settings_Model;
      Path     : String);

   --  Add Path as the oldest recent item so far, as a settings file lists
   --  them (freshest first): an invalid path, one already listed, or one past
   --  Max_Recent_Items is left out.
   --
   --  @param Settings Settings model updated in place.
   --  @param Path Full item or folder path read from the file.
   procedure Add_Recent
     (Settings : in out Settings_Model;
      Path     : String);

   --  Clear the entire recently-opened list.
   --
   --  @param Settings Settings model updated in place.
   procedure Clear_Recent
     (Settings : in out Settings_Model);

   --  Set_Label for each of Paths, in one pass over the stored labels: the
   --  same result as calling it per path, without a search of every label
   --  per path (labelling a large selection was quadratic).
   --
   --  @param Settings Settings model updated in place.
   --  @param Paths Full item or folder paths to label.
   --  @param Label Color label to assign, or No_Label to clear.
   procedure Set_Labels
     (Settings : in out Settings_Model;
      Paths    : String_Vectors.Vector;
      Label    : Files.Preference_Types.Color_Label);

   --  Whether Text can be kept as a note: not empty or too long, and on one
   --  line.
   --
   --  @param Text The note.
   --  @return True when Set_Notes keeps it.
   function Can_Keep_Note (Text : String) return Boolean;

   --  Write Note about each of Paths, in place of what was written before.
   --
   --  @param Settings Settings model updated in place.
   --  @param Paths Full item or folder paths.
   --  @param Note The note (Note_Is_Valid), or "" to keep none.
   procedure Set_Notes
     (Settings : in out Settings_Model;
      Paths    : String_Vectors.Vector;
      Note     : String);

   --  Path-keyed notes, as indexed by Index_Paths.
   package Path_Note_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => String,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  Path-keyed color labels, as indexed by Index_Paths.
   package Path_Label_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Files.Preference_Types.Color_Label,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=",
      "="             => Files.Preference_Types."=");

   --  Favorite paths, as indexed by Index_Paths.
   package Path_Sets renames Files.Types.String_Sets;

   --  What one read of a settings file keeps of the favorites and labels
   --  it has read so far, by the form each path is matched in: each path
   --  read is then matched by one lookup, not against every one read before
   --  it (n squared comparisons, each of which, on macOS, asks the volume
   --  whether it folds case). Declare one per read; it starts empty and is
   --  rebuilt whenever it does not account for every entry.
   type Path_Loader is limited private;

   --  Add_Favorite for a settings file being read, matched through Loader.
   --
   --  @param Settings Settings model being read.
   --  @param Loader The read's index of what it has read.
   --  @param Path Full item or folder path read from the file.
   procedure Load_Favorite
     (Settings : in out Settings_Model;
      Loader   : in out Path_Loader;
      Path     : String);

   --  Set_Label for a settings file being read, matched through Loader.
   --
   --  @param Settings Settings model being read.
   --  @param Loader The read's index of what it has read.
   --  @param Path Full item or folder path to label.
   --  @param Label Color label to assign, or No_Label to clear.
   procedure Load_Label
     (Settings : in out Settings_Model;
      Loader   : in out Path_Loader;
      Path     : String;
      Label    : Files.Preference_Types.Color_Label);

   --  Set_Notes of one path for a settings file being read, matched through
   --  Loader.
   --
   --  @param Settings Settings model being read.
   --  @param Loader The read's index of what it has read.
   --  @param Path Full item or folder path the note is about.
   --  @param Note The note, or "" for none.
   procedure Load_Note
     (Settings : in out Settings_Model;
      Loader   : in out Path_Loader;
      Path     : String;
      Note     : String);

   --  How paths in Directory are matched: folded on every path on Windows,
   --  as Directory's volume folds names on macOS (a volume query, so ask once
   --  per folder), exactly elsewhere; Ask_Each_Path on macOS for "" (a view
   --  of no one folder).
   --
   --  @param Directory The folder whose items will be asked about, or "".
   --  @return The matching that folder's paths take.
   function Folding_In (Directory : String) return Files.Text_Case.Path_Folding;

   --  The favorites and labels of one settings model, hashed by path so a
   --  caller that asks about many paths (one view snapshot asks once per
   --  listed item) pays one lookup per path instead of a scan of both lists.
   --  It is a copy: build it again after the settings change.
   type Path_Index is record
      Favorites : Path_Sets.Set;
      Labels    : Path_Label_Maps.Map;
      Notes     : Path_Note_Maps.Map;
      --  How a path asked about is matched (Index_Paths' Folding).
      Folding   : Files.Text_Case.Path_Folding := Files.Text_Case.Ask_Each_Path;
   end record;

   --  Index the favorites and labels of Settings by path.
   --
   --  @param Settings Settings model to index.
   --  @param Folding How the paths later asked about are matched: the
   --    folder's, from Folding_In, when they all lie in one folder.
   --  @return Index answering as Is_Favorite and Label_Of on Settings do.
   function Index_Paths
     (Settings : Settings_Model;
      Folding  : Files.Text_Case.Path_Folding)
      return Path_Index;

   --  Report whether Path is a stored favorite, as Is_Favorite on the indexed
   --  settings would.
   --
   --  @param Index Index built by Index_Paths.
   --  @param Path Full item or folder path to test.
   --  @return True when Path is a stored favorite, False otherwise.
   function Is_Favorite
     (Index : Path_Index;
      Path  : String)
      return Boolean;

   --  Return the color label stored for Path, as Label_Of on the indexed
   --  settings would.
   --
   --  @param Index Index built by Index_Paths.
   --  @param Path Full item or folder path to look up.
   --  @return The stored color label, or No_Label when Path has none.
   function Label_Of
     (Index : Path_Index;
      Path  : String)
      return Files.Preference_Types.Color_Label;

   --  Return the note kept about Path in the indexed settings.
   --
   --  @param Index Index built by Index_Paths.
   --  @param Path Full item or folder path to look up.
   --  @return The note, or "" when there is none.
   function Note_Of (Index : Path_Index; Path : String) return String;

   --  Follow renames, moves and removals, in the order they were made: every
   --  label, favorite and recent path that is a move's path, or lies inside
   --  that folder, is rewritten to the same place under its new path, or
   --  dropped when it was removed -- in one pass over the stored paths,
   --  whatever the number of moves. A path is matched by key (as two
   --  spellings of one path are), head by head, so a spelling of different
   --  length (another normalization) still follows. A saved search's folder
   --  follows too, but one removed leaves its search as it is.
   --
   --  @param Settings Settings model updated in place.
   --  @param Moves The moves, oldest first.
   --  @param Changed True when any stored path was rewritten or dropped.
   procedure Follow_Path_Moves
     (Settings : in out Settings_Model;
      Moves    : Files.Types.Path_Move_Vectors.Vector;
      Changed  : out Boolean);

private

   --  Where each label stands in the settings, by the form its path is
   --  matched in.
   package Label_Position_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Positive,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   type Path_Loader is limited record
      Favorites : Path_Sets.Set;
      Labels    : Label_Position_Maps.Map;
   end record;

   --  Add Path as the last favorite, as a settings file lists it (Load_Favorite
   --  matches against every favorite instead of an index): an invalid
   --  path or one already a favorite is left out, so the favorites never
   --  repeat.
   --
   --  @param Settings Settings model updated in place.
   --  @param Path Full item or folder path read from the file.
   procedure Add_Favorite
     (Settings : in out Settings_Model;
      Path     : String);

   --  Return the color label stored for Path, one path at a time (a caller
   --  asking about many builds a Path_Index once; the suite asks this).
   --
   --  @param Settings Settings model to query.
   --  @param Path Full item or folder path to look up.
   --  @return The stored color label, or No_Label when Path has none.
   function Label_Of
     (Settings : Settings_Model;
      Path     : String)
      return Files.Preference_Types.Color_Label;

   --  Assign Label to Path, replacing any existing label. Passing No_Label
   --  clears Path's label by removing its stored entry. The empty path is
   --  ignored.
   --
   --  @param Settings Settings model updated in place.
   --  @param Path Full item or folder path to label.
   --  @param Label Color label to assign, or No_Label to clear.
   procedure Set_Label
     (Settings : in out Settings_Model;
      Path     : String;
      Label    : Files.Preference_Types.Color_Label);
   --  Whether every stored path is matched without regard to case
   --  (Windows). Test seam (Files.Settings.Path_References.Testing), so the
   --  Windows matching is checked on every host.
   Folds_Paths : Boolean := Hostkit.Host."=" (Hostkit.Host.Current, Hostkit.Host.Windows);

   --  Whether the host asks each path's volume instead (macOS).
   Asks_Volume : constant Boolean := Hostkit.Host."=" (Hostkit.Host.Current, Hostkit.Host.MacOS);

end Files.Settings.Path_References;

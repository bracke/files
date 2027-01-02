with Ada.Calendar;
with Ada.Containers.Indefinite_Hashed_Sets;
with Ada.Containers.Vectors;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;

with Guikit.Shared_Bytes;
with Hostkit;
with Hostkit.Metadata;

--  Shared value types used across the files model, commands, and rendering.
package Files.Types is
   --  The time a record holds when it has none: a date no file carries, so
   --  it is never mistaken for one (the matching Available flag says so too).
   Unknown_Time : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (1901, 1, 1);

   --  How many bytes a streaming read or copy moves per call: the size of
   --  the one buffer every such loop reuses.
   IO_Chunk_Bytes : constant := 64 * 1024;

   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

   --  Hostkit's own vector of strings, so a list files builds is handed to
   --  the host as it is, with no copy between two like instantiations.
   package String_Vectors renames Hostkit.String_Vectors;

   --  A set of strings compared exactly (case included): paths, names,
   --  keys. A caller that folds case folds the strings it puts in.
   package String_Sets is new Ada.Containers.Indefinite_Hashed_Sets
     (Element_Type        => String,
      Hash                => Ada.Strings.Hash,
      Equivalent_Elements => "=");

   --  What became of an item whose labels, favorites and recent entries
   --  should follow it: it now lives elsewhere, or it is gone for good.
   type Path_Move_Kind is (Moved, Removed);

   --  One rename, move or removal. To is the new full path of a Moved item
   --  and empty for a Removed one.
   type Path_Move is record
      From : UString;
      To   : UString;
      Kind : Path_Move_Kind := Moved;
   end record;

   package Path_Move_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Path_Move);

   --  Byte buffer type shared with the renderer-agnostic draw model, which
   --  renames the same Guikit.Shared_Bytes instance: application code keeps
   --  using Files.Types.Byte_Vectors without depending on the draw model.
   package Byte_Vectors renames Guikit.Shared_Bytes.Byte_Vectors;

   --  A numeric user or group id. Re-exported from Hostkit.Metadata, which
   --  reads and sets them: uid_t and gid_t are unsigned 32-bit, and ids from
   --  2**31 up are real ones (an idmapped mount, NFS's nobody at 4294967294),
   --  so a Natural cannot hold them. `use type Files.Types.Account_Id` makes
   --  its operators visible.
   subtype Account_Id is Hostkit.Metadata.Account_Id;
   subtype Parsed_Account_Id is Hostkit.Metadata.Parsed_Account_Id;

   --  The id in decimal, without a leading blank: "4294967294".
   --
   --  @param Id Account id to print.
   --  @return Its decimal digits.
   function Account_Image (Id : Account_Id) return String
     renames Hostkit.Metadata.Account_Image;

   --  Read a decimal id: ASCII digits only, at most 4294967295. Never raises.
   --
   --  @param Text Candidate decimal id.
   --  @return Whether Text is a valid id, and the id when it is.
   function Parse_Account_Id (Text : String) return Parsed_Account_Id
     renames Hostkit.Metadata.Parse_Account_Id;

   --  The field items are sorted by: the one enumeration the model, the
   --  settings file and the sort commands share. This declaration order is
   --  the sort menu's row order. The settings file stores each field as its
   --  own token (Files.Settings owns that mapping), never as a position.
   type Sort_Field is
     (Sort_Name,
      Sort_Size,
      Sort_Type,
      Sort_Created,
      Sort_Changed,
      --  Folders apart from files: folders first ascending, files first
      --  descending, each group by name.
      Sort_Kind,
      --  What the media columns show, as far as it is read by then; an item
      --  without it comes last either way.
      Sort_Length,
      Sort_Artist,
      Sort_Dimensions,
      Sort_Taken);

   subtype Media_Sort_Field is Sort_Field range Sort_Length .. Sort_Taken;

   --  What is known of a listed folder's full size (all it holds), for the
   --  status bar's totals mode: not shown (the mode is off, or the item is
   --  no folder), waiting to be counted, being counted (a size so far),
   --  known, or not measurable.
   type Folder_Total_State is
     (Total_Not_Shown,
      Total_Waiting,
      Total_Counting,
      Total_Known,
      Total_Unmeasured);

   --  The listing policy a directory load applies: whether hidden entries are
   --  listed, and the order the listed items are sorted into. A load reads only
   --  these from the settings for filtering and ordering, so a caller with its
   --  own policy (emptying the Trash lists hidden payloads too) states it here
   --  instead of editing a copy of the whole settings.
   type Listing_Options is record
      Show_Hidden    : Boolean := False;
      Sort_Field     : Files.Types.Sort_Field := Sort_Name;
      Sort_Ascending : Boolean := True;
   end record;

   type Item_Kind is
     (Directory_Item,
      Regular_File_Item,
      Symlink_Item,
      Executable_Item,
      Unknown_Item,
      Other_Item);

   --  The kinds of item whose content a read of the item sees: a regular
   --  file, executable or not: what content search reads, Quick Look shows
   --  as text, and an item's size is read from.
   subtype File_Content_Kind is Item_Kind
     with Static_Predicate => File_Content_Kind in Regular_File_Item | Executable_Item;

   --  An item's state in the git repository whose work tree holds it, as a
   --  file manager marks it; for a folder, the strongest of what it holds.
   --  In rising strength, so the strongest of several is the largest.
   --  No_Git_Mark: outside any work tree, unchanged, or not yet looked at.
   --  Git_Ignored: matched by an ignore rule. Git_Untracked: new, not added.
   --  Git_Added: added to the index, new since the last commit.
   --  Git_Modified: changed (in the work tree, the index, or deleted inside).
   --  Git_Conflicted: unmerged in a merge that stopped on a conflict.
   type Git_Mark is (No_Git_Mark, Git_Ignored, Git_Untracked, Git_Added, Git_Modified, Git_Conflicted);

   --  Where a search in contents found something in a file.
   --
   --  @field Number The line, or the page, from 1; 0 when there is no such
   --    place.
   --  @field On_Page Number is a page's.
   --  @field Unnumbered Number is a line of the text read out of a document,
   --    which its reader knows no number of.
   --  @field Match What was found, as the file has it.
   --  @field Around It with the text around it, on one line.
   --  @field Copies How many files hold the same, this one counted, where a
   --    search for duplicates found it; 0 for any other.
   --  @field Group Which of the groups of equal files it is in, from 1.
   type Text_Place is record
      Number  : Natural := 0;
      On_Page : Boolean := False;
      Unnumbered : Boolean := False;
      Match   : UString;
      Around  : UString;
      Copies  : Natural := 0;
      Group   : Natural := 0;
   end record;
end Files.Types;

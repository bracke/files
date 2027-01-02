with Ada.Calendar;
with Files.IO.Fs_Primitives;
with Files.Jobs.Context;
with Files.Diagnostics;
with Files.Path_Checks;
with Hostkit.Fs;
with Ada.Strings.Unbounded;

with Files.Filter_Terms;

package body Files.File_System.Search is

   --  Whether an item is what Kind says is left over: a folder that holds
   --  nothing, hidden entries included, or a link whose target is not there.
   --  A folder that cannot be read, and a link whose target the host will not
   --  answer for, are neither.
   function Is_Leftover (Item : Directory_Item; Kind : Files.Filter_Terms.Leftover_Kind) return Boolean is separate;

   --  Whether Item passes Filter's terms besides the words, ages taken at Now.
   function Passes_Terms
     (Filter   : Files.Filter_Terms.Terms;
      Item     : Directory_Item;
      Now      : Ada.Calendar.Time;
      Labelled : access function (Path : String) return Boolean)
      return Boolean is
     (Files.Filter_Terms.Passes
        (Filter,
         Files.File_Types.Filter_Type_Of
           (Files.Types."=" (Item.Kind, Files.Types.Directory_Item),
            Ada.Strings.Unbounded.To_String (Item.Filetype)),
         Item.Size_Available, Item.Size, Item.Modified_Available, Item.Modified_Time, Now)
      --  The walk began at the folder in: names.
      and then Files.Filter_Terms.Passes_Place
        (Filter, Ada.Strings.Unbounded.To_String (Item.Full_Path), Below_Root => True)
      and then
        ((Ada.Strings.Unbounded.Length (Filter.Label) = 0
          and then Ada.Strings.Unbounded.Length (Filter.Note) = 0)
         or else (Labelled /= null and then Labelled (Ada.Strings.Unbounded.To_String (Item.Full_Path))))
      --  Last, as it asks the disk.
      and then Is_Leftover (Item, Filter.Leftover));

   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   --  What a search makes of one listed item: a match, no match, or one it
   --  could not search (the answer is Incomplete).
   type Search_Verdict is (Found, Passed, Undecided);

   --  The one walk behind both searches: from Root_Path down real
   --  folders only (a linked folder is an item, so cycles are impossible),
   --  at most Max_Search_Depth deep, cancellable.
   --  Every listed entry Wanted keeps is built into an item and judged by
   --  Judge; folders are descended into whether wanted or not. A folder
   --  below the root that cannot be read, or lies too deep, is skipped
   --  (Incomplete); a match past Max_Items ends the walk (Truncated). Only
   --  an unreadable root fails.
   --
   --  @param Root_Path Directory where the walk starts, unless Filter names
   --    another; "." there keeps it out of the subfolders.
   --  @param Filter What is searched for, of which the walk reads where.
   --  @param Classes Filetype and icon maps items are classified by.
   --  @param Options Hidden-entry and sort policy.
   --  @param Wanted Which listed entries to build into items, besides folders.
   --  @param Judge The search's verdict on one built item, and where in it
   --    a match was found.
   --    A judge that takes long calls its Pulse now and then, by which
   --    Report hears what is found so far.
   --  @param Max_Items How many matches to keep.
   --  @param Report Told what is found so far, or null.
   --  @return The matches in walk order, and whether the walk was cut short.
   function Search_Tree
     (Root_Path : String;
      Filter    : Files.Filter_Terms.Terms;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Wanted    : not null access function (Name : String; Kind : Files.Types.Item_Kind) return Boolean;
      Judge     : not null access function
        (Item  : Directory_Item;
         Pulse : not null access procedure;
         Place : out Files.Types.Text_Place) return Search_Verdict;
      Max_Items : Natural;
      Report    : access procedure (Found : Item_Vectors.Vector))
      return Recursive_Search_Result is separate;

   function Search_Contents
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Labelled  : access function (Path : String) return Boolean := null;
      Report    : access procedure (Found : Item_Vectors.Vector) := null)
      return Recursive_Search_Result is separate;

   function Search_Names
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Max_Items : Natural := Max_Search_Results;
      Labelled  : access function (Path : String) return Boolean := null;
      Report    : access procedure (Found : Item_Vectors.Vector) := null)
      return Recursive_Search_Result
   is separate;

   --  The files below Root_Path that another one there holds the same bytes
   --  as: those of one size compared by their start, then by all they hold.
   --  Empty files, and another name of the same file (a hard link), are none.
   --  Each says how many are alike and in which group (Directory_Item.Found),
   --  the largest first. Filter's words are looked for in names.
   function Search_Duplicates
     (Root_Path : String;
      Filter    : Files.Filter_Terms.Terms;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Labelled  : access function (Path : String) return Boolean := null;
      Report    : access procedure (Found : Item_Vectors.Vector) := null)
      return Recursive_Search_Result is separate;

   function Search_Folder_With
     (Root_Path : String;
      Search    : not null access function return Recursive_Search_Result)
      return Folder_Search_Result
   is
      --  Taken before the walk: a change made while it runs (an entry added
      --  to the root after it was listed) then leaves the results stale.
      Before : constant Directory_Signature := Directory_State (Root_Path);
      Found  : constant Recursive_Search_Result := Search.all;
   begin
      if not Found.Success then
         return (Success => False, Error_Key => Found.Error_Key, others => <>);
      end if;
      return
        (Success   => True,
         Items     => Found.Items,
         Error_Key => Null_Unbounded_String,
         Notice    => To_Unbounded_String (Notice_Of (Found)),
         Looked_At => Found.Looked_At,
         Signature => Before);
   end Search_Folder_With;

   function Search_Folder
     (Root_Path : String;
      Query     : String;
      Scope     : Files.UI_Types.Tree_Search_Scope;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Labelled  : access function (Path : String) return Boolean := null;
      Report    : access procedure (Found : Item_Vectors.Vector) := null)
      return Folder_Search_Result
   is
      use type Files.UI_Types.Search_Scope;
      Filter : constant Files.Filter_Terms.Terms := Files.Filter_Terms.Parse (Query);

      function Walk return Recursive_Search_Result is
        (if Filter.Duplicates
         then Search_Duplicates (Root_Path, Filter, Classes, Options, Labelled, Report)
         elsif Scope = Files.UI_Types.Search_Contents
         then Search_Contents (Root_Path, Query, Classes, Options, Labelled, Report)
         else Search_Names (Root_Path, Query, Classes, Options, Labelled => Labelled, Report => Report));
   begin
      return Search_Folder_With (Root_Path, Walk'Access);
   end Search_Folder;

end Files.File_System.Search;

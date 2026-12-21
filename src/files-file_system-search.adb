with Ada.Calendar;
with Files.Filter_Terms;
with Files.IO.Fs_Primitives;
with Files.Jobs.Context;
with Files.Diagnostics;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.IO.Errors;
with Files.Text_Case;

package body Files.File_System.Search is

   --  Whether Item passes Filter's terms besides the name, ages taken at Now.
   function Passes_Terms
     (Filter : Files.Filter_Terms.Terms;
      Item   : Directory_Item;
      Now    : Ada.Calendar.Time)
      return Boolean is
     (Files.Filter_Terms.Passes
        (Filter,
         Files.File_Types.Filter_Type_Of
           (Files.Types."=" (Item.Kind, Files.Types.Directory_Item),
            Ada.Strings.Unbounded.To_String (Item.Filetype)),
         Item.Size_Available, Item.Size, Item.Modified_Available, Item.Modified_Time, Now));

   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   --  What a search makes of one listed item: a match, no match, one it
   --  could not search (the answer is Incomplete), or a limit reached (the
   --  walk ends, Truncated).
   type Search_Verdict is (Found, Passed, Undecided, Exhausted);

   --  The one bounded walk behind both searches: from Root_Path down real
   --  folders only (a linked folder is an item, so cycles are impossible),
   --  at most Max_Search_Depth deep and 100,000 listed entries, cancellable.
   --  Every listed entry Wanted keeps is built into an item and judged by
   --  Judge; folders are descended into whether wanted or not. A folder
   --  below the root that cannot be read is skipped (Incomplete); a limit
   --  reached ends the walk (Truncated). Only an unreadable root fails.
   --
   --  @param Root_Path Directory where the walk starts.
   --  @param Classes Filetype and icon maps items are classified by.
   --  @param Options Hidden-entry and sort policy.
   --  @param Wanted Which listed entries to build into items, besides folders.
   --  @param Judge The search's verdict on one built item.
   --  @param Max_Items How many matches to keep.
   --  @return The matches in walk order, and whether the walk was cut short.
   function Search_Tree
     (Root_Path : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Wanted    : not null access function (Name : String; Kind : Files.Types.Item_Kind) return Boolean;
      Judge     : not null access function (Item : Directory_Item) return Search_Verdict;
      Max_Items : Natural)
      return Recursive_Search_Result is separate;

   function Search_Contents
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options)
      return Recursive_Search_Result is separate;

   function Search_Names
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Max_Items : Natural := Max_Search_Results)
      return Recursive_Search_Result
   is separate;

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
         Signature => Before);
   end Search_Folder_With;

   function Search_Folder
     (Root_Path : String;
      Query     : String;
      Scope     : Files.UI_Types.Tree_Search_Scope;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options)
      return Folder_Search_Result
   is
      use type Files.UI_Types.Search_Scope;

      function Walk return Recursive_Search_Result is
        (if Scope = Files.UI_Types.Search_Contents
         then Search_Contents (Root_Path, Query, Classes, Options)
         else Search_Names (Root_Path, Query, Classes, Options));
   begin
      return Search_Folder_With (Root_Path, Walk'Access);
   end Search_Folder;

end Files.File_System.Search;

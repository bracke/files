with Ada.Calendar;
with Files.Filter_Terms;
with Files.Text_Case;

separate (Files.File_System.Search)
function Search_Names
  (Root_Path : String;
   Query     : String;
   Classes   : Files.File_Types.Classification;
   Options   : Files.Types.Listing_Options;
   Max_Items : Natural := Max_Search_Results)
   return Recursive_Search_Result
is
   --  The name the query holds, and its terms besides (size>10M, type:image).
   Filter           : constant Files.Filter_Terms.Terms := Files.Filter_Terms.Parse (Query);
   With_Terms       : constant Boolean := Files.Filter_Terms.Has_Terms (Filter);
   Now              : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   Normalized_Query : constant String := Files.Text_Case.Fold_Case (To_String (Filter.Name));

   function Matches (Name : String) return Boolean is
   begin
      return Normalized_Query = ""
        or else Ada.Strings.Fixed.Index (Files.Text_Case.Fold_Case (Name), Normalized_Query) > 0;
   end Matches;

   --  Only names that match are built into full items: the name match is
   --  far cheaper per entry than building one.
   function Wanted (Name : String; Kind : Files.Types.Item_Kind) return Boolean is
      pragma Unreferenced (Kind);
   begin
      return Matches (Name);
   end Wanted;

   function Judge (Item : Directory_Item) return Search_Verdict is
   begin
      return
        (if Matches (To_String (Item.Name)) and then (not With_Terms or else Passes_Terms (Filter, Item, Now))
         then Found
         else Passed);
   end Judge;
begin
   return Search_Tree (Root_Path, Classes, Options, Wanted'Access, Judge'Access, Max_Items);
end Search_Names;

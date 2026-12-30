with Ada.Calendar;

separate (Files.File_System.Search)
function Search_Names
  (Root_Path : String;
   Query     : String;
   Classes   : Files.File_Types.Classification;
   Options   : Files.Types.Listing_Options;
   Max_Items : Natural := Max_Search_Results;
   Labelled  : access function (Path : String) return Boolean := null;
   Report    : access procedure (Found : Item_Vectors.Vector) := null)
   return Recursive_Search_Result
is
   --  The words the query holds, and its terms besides (size>10M, type:image).
   Filter     : constant Files.Filter_Terms.Terms := Files.Filter_Terms.Parse (Query);
   With_Terms : constant Boolean := Files.Filter_Terms.Has_Terms (Filter);
   Now        : constant Ada.Calendar.Time := Ada.Calendar.Clock;

   --  Only names that match are built into full items: the name match is
   --  far cheaper per entry than building one.
   function Wanted (Name : String; Kind : Files.Types.Item_Kind) return Boolean is
      pragma Unreferenced (Kind);
   begin
      return Files.Filter_Terms.Matches_Name (Filter, Name);
   end Wanted;

   function Judge
     (Item  : Directory_Item;
      Pulse : not null access procedure;
      Place : out Files.Types.Text_Place) return Search_Verdict
   is
      pragma Unreferenced (Pulse);
   begin
      Place := (others => <>);
      return
        (if Files.Filter_Terms.Matches_Name (Filter, To_String (Item.Name))
           and then (not With_Terms or else Passes_Terms (Filter, Item, Now, Labelled))
         then Found
         else Passed);
   end Judge;
begin
   return Search_Tree (Root_Path, Filter, Classes, Options, Wanted'Access, Judge'Access, Max_Items, Report);
end Search_Names;

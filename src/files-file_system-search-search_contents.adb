with Ada.Calendar;

separate (Files.File_System.Search)
function Search_Contents
  (Root_Path : String;
   Query     : String;
   Classes   : Files.File_Types.Classification;
   Options   : Files.Types.Listing_Options;
   Labelled  : access function (Path : String) return Boolean := null)
   return Recursive_Search_Result
is
   Max_Bytes  : constant := 64 * 1024;
   Max_Files  : constant := 20_000;
   Files_Read : Natural := 0;
   --  The words the query holds, and its terms besides (size>10M).
   Filter     : constant Files.Filter_Terms.Terms := Files.Filter_Terms.Parse (Query);
   With_Terms : constant Boolean := Files.Filter_Terms.Has_Terms (Filter);
   Reads      : constant Boolean := Files.Filter_Terms.Asks_Contents (Filter);
   Now        : constant Ada.Calendar.Time := Ada.Calendar.Clock;

   --  Only what is read is built into an item (folders always are).
   function Wanted (Name : String; Kind : Files.Types.Item_Kind) return Boolean is
   begin
      return Kind in Files.Types.File_Content_Kind and then Files.Filter_Terms.Name_Allows_Contents (Filter, Name);
   end Wanted;

   function Judge (Item : Directory_Item) return Search_Verdict is
   begin
      if Item.Kind not in Files.Types.File_Content_Kind
        or else (With_Terms and then not Passes_Terms (Filter, Item, Now, Labelled))
      then
         return Passed;
      elsif not Reads then
         return Found;
      elsif Files_Read >= Max_Files then
         return Exhausted;
      end if;
      Files_Read := Files_Read + 1;
      declare
         Read_Ok : Boolean;
         Bytes   : constant String := Read_Preview_Text (To_String (Item.Full_Path), Max_Bytes + 1, Read_Ok);
         --  What is searched: the first Max_Bytes, as text, decoded once
         --  (Searchable_Text drops a character the cut split).
         Text : constant String :=
           Files.Text_Encoding.Searchable_Text
             ((if Bytes'Length > Max_Bytes then Bytes (Bytes'First .. Bytes'First - 1 + Max_Bytes) else Bytes),
              Complete => Bytes'Length <= Max_Bytes);
      begin
         if not Read_Ok then
            return Undecided;
         elsif Text_Matches (Filter, Text) then
            return Found;
         elsif Bytes'Length > Max_Bytes and then not Files.Text_Encoding.Looks_Binary (Text) then
            --  A text file longer than is read and no match in what was:
            --  its match could lie past it.
            return Undecided;
         end if;
         return Passed;
      end;
   end Judge;
begin
   return Search_Tree (Root_Path, Filter, Classes, Options, Wanted'Access, Judge'Access, Max_Search_Results);
end Search_Contents;

with Ada.Calendar;
with Ada.Real_Time;
with Files.Documents;
with Files.File_System.Text_Pieces;
with Files.File_System.Thumbnails;
with Files.Filter_Terms.Contents;
with Files.Timing;

separate (Files.File_System.Search)
function Search_Contents
  (Root_Path : String;
   Query     : String;
   Classes   : Files.File_Types.Classification;
   Options   : Files.Types.Listing_Options;
   Labelled  : access function (Path : String) return Boolean := null)
   return Recursive_Search_Result
is
   Max_Files  : constant := 20_000;
   Files_Read : Natural := 0;
   --  How long the search reads PDFs in all: laying out a page takes far
   --  longer than reading a text of its length.
   Pdf_Limit  : constant Duration := 60.0;
   Pdf_Time   : Duration := 0.0;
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

   --  Search a PDF's pages while there is time; True when all were read.
   function Scan_Pages (Path : String; State : in out Files.Filter_Terms.Contents.Scan) return Boolean is
      Started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Opened  : Boolean;
      In_Time : Boolean := True;

      function Take_Page (Page : Positive; Text : String) return Boolean is
      begin
         Files.Filter_Terms.Contents.Add (State, Text, Page);
         In_Time := Pdf_Time + Files.Timing.Time_Since (Ada.Real_Time.Clock, Started) < Pdf_Limit;
         return In_Time and then not Files.Filter_Terms.Contents.Is_Decided (State)
           and then not Files.Jobs.Context.Cancelled;
      end Take_Page;
   begin
      if Pdf_Time >= Pdf_Limit then
         return False;
      end if;
      Files.Documents.Read_Pages (Path, Take_Page'Access, Opened);
      Pdf_Time := Pdf_Time + Files.Timing.Time_Since (Ada.Real_Time.Clock, Started);
      return Opened and then In_Time;
   end Scan_Pages;

   function Judge (Item : Directory_Item; Place : out Files.Types.Text_Place) return Search_Verdict is
      State : Files.Filter_Terms.Contents.Scan := Files.Filter_Terms.Contents.Start (Filter);
      Path  : constant String := To_String (Item.Full_Path);
      Whole : Boolean;
   begin
      Place := (others => <>);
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
      if Files.File_System.Thumbnails.Is_Pdf_Item (Item.Kind, To_String (Item.Filetype), To_String (Item.Name)) then
         Whole := Scan_Pages (Path, State);
      else
         declare
            Is_Text : Boolean;

            function Take (Piece : String) return Boolean is
            begin
               Files.Filter_Terms.Contents.Add (State, Piece);
               return not Files.Filter_Terms.Contents.Is_Decided (State);
            end Take;
         begin
            Files.File_System.Text_Pieces.Read (Path, Take'Access, Is_Text, Whole);
            if not Is_Text then
               return (if Whole then Passed else Undecided);
            end if;
         end;
      end if;
      if (Whole or else Files.Filter_Terms.Contents.Is_Decided (State))
        and then Files.Filter_Terms.Contents.Matches (State)
      then
         Place := Files.Filter_Terms.Contents.Place_Of (State);
         return Found;
      end if;
      return (if Whole or else Files.Filter_Terms.Contents.Is_Decided (State) then Passed else Undecided);
   end Judge;
begin
   return Search_Tree (Root_Path, Filter, Classes, Options, Wanted'Access, Judge'Access, Max_Search_Results);
end Search_Contents;

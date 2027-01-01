with Ada.Calendar;
with Files.Documents;
with Files.File_System.Readable_Text;
with Files.File_System.Text_Pieces;
with Files.File_System.Thumbnails;
with Files.Filter_Terms.Contents;

separate (Files.File_System.Search)
function Search_Contents
  (Root_Path : String;
   Query     : String;
   Classes   : Files.File_Types.Classification;
   Options   : Files.Types.Listing_Options;
   Labelled  : access function (Path : String) return Boolean := null;
   Report    : access procedure (Found : Item_Vectors.Vector) := null)
   return Recursive_Search_Result
is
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

   --  Search a PDF's pages; True when it could be read.
   function Scan_Pages
     (Path  : String;
      Pulse : not null access procedure;
      State : in out Files.Filter_Terms.Contents.Scan) return Boolean
   is
      Opened : Boolean;

      function Take_Page (Page : Positive; Text : String) return Boolean is
      begin
         Files.Filter_Terms.Contents.Add (State, Text, Page);
         Pulse.all;
         return not Files.Filter_Terms.Contents.Is_Decided (State) and then not Files.Jobs.Context.Cancelled;
      end Take_Page;
   begin
      Files.Documents.Read_Pages (Path, Take_Page'Access, Opened);
      return Opened;
   end Scan_Pages;

   --  Search the text a document or a book holds packed; True when it could
   --  be read to its end.
   function Scan_Held
     (Path  : String;
      Pulse : not null access procedure;
      State : in out Files.Filter_Terms.Contents.Scan) return Boolean
   is
      --  How much is looked through at once: whole lines.
      Piece_Bytes : constant := 64 * 1024;
      Held  : constant Files.File_System.Readable_Text.Text_Read := Files.File_System.Readable_Text.Read (Path);
      Piece : Unbounded_String;

      procedure Search_Piece is
      begin
         if Length (Piece) > 0 then
            Files.Filter_Terms.Contents.Add (State, To_String (Piece));
            Piece := Null_Unbounded_String;
            Pulse.all;
         end if;
      end Search_Piece;
   begin
      for Index in 1 .. Held.Lines.Length loop
         Append (Piece, Held.Lines (Index));
         Append (Piece, ASCII.LF);
         if Length (Piece) >= Piece_Bytes then
            Search_Piece;
            exit when Files.Filter_Terms.Contents.Is_Decided (State) or else Files.Jobs.Context.Cancelled;
         end if;
      end loop;
      Search_Piece;
      --  No line at all: it is encrypted or damaged, or has no text.
      return not Held.Truncated and then not Held.Lines.Is_Empty;
   end Scan_Held;

   function Judge
     (Item  : Directory_Item;
      Pulse : not null access procedure;
      Place : out Files.Types.Text_Place) return Search_Verdict
   is
      State : Files.Filter_Terms.Contents.Scan := Files.Filter_Terms.Contents.Start (Filter);
      Path  : constant String := To_String (Item.Full_Path);
      Whole : Boolean;
      In_Document : constant Boolean :=
        Files.File_System.Readable_Text.Kind_Of (Item.Kind, To_String (Item.Filetype), To_String (Item.Name))
          in Files.File_System_Types.Book_Text | Files.File_System_Types.Document_Text;
   begin
      Place := (others => <>);
      if Item.Kind not in Files.Types.File_Content_Kind
        or else (With_Terms and then not Passes_Terms (Filter, Item, Now, Labelled))
      then
         return Passed;
      elsif not Reads then
         return Found;
      end if;
      if Files.File_System.Thumbnails.Is_Pdf_Item (Item.Kind, To_String (Item.Filetype), To_String (Item.Name))
        and then not Files.File_System.Thumbnails.Is_Postscript_Instead (Path)
      then
         Whole := Scan_Pages (Path, Pulse, State);
      elsif In_Document then
         Whole := Scan_Held (Path, Pulse, State);
      else
         declare
            Is_Text : Boolean;

            function Take (Piece : String) return Boolean is
            begin
               Files.Filter_Terms.Contents.Add (State, Piece);
               Pulse.all;
               return not Files.Filter_Terms.Contents.Is_Decided (State) and then not Files.Jobs.Context.Cancelled;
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
         Place.Unnumbered := In_Document;
         return Found;
      end if;
      return
        (if (Whole or else Files.Filter_Terms.Contents.Is_Decided (State))
           and then not Files.Filter_Terms.Contents.Is_Unsure (State)
         then Passed else Undecided);
   end Judge;
begin
   return Search_Tree (Root_Path, Filter, Classes, Options, Wanted'Access, Judge'Access, Max_Search_Results,
                       Report);
end Search_Contents;

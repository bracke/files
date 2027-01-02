with Ada.Containers.Ordered_Sets;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Hostkit.Fs;
with Pdflib;
with Files.Documents.Held_Files;
with Files.Text_Basics;
with Pdflib.Contexts;
with Pdflib.Documents;
with Pdflib.Limits;
with Pdflib.Page_Copies;
with Pdflib.Pages;

package body Files.Documents.Joining is
   use Ada.Strings.Unbounded;
   use type Pdflib.Status;

   package Page_Sets is new Ada.Containers.Ordered_Sets (Positive);

   --  A document, and what it is read from, which outlives it: pages are
   --  copied only from a file that is known to stay as it was.
   type Source is limited record
      Input   : aliased Held_Files.Held_File;
      Context : Pdflib.Contexts.Context;
      Doc     : Pdflib.Documents.Document;
   end record;

   procedure Open (Item : in out Source; Path : String; Status : out Pdflib.Status) is
      Opened : Boolean;
   begin
      Held_Files.Open (Item.Input, Path, Opened);
      if not Opened then
         Status := Pdflib.IO_Error;
         return;
      end if;
      Item.Context.Create (Pdflib.Limits.Default_Profile, Status);
      if Status = Pdflib.Success then
         Pdflib.Documents.Open_Source (Item.Doc, Item.Input'Unchecked_Access, Item.Context, Status);
      end if;
   end Open;

   --  Write the pages chosen of First, and of Second where one is named, to a
   --  new file at Made.
   procedure Write_Pages
     (First, Second : Source;
      Pages         : Pdflib.Page_Copies.Choice_Vectors.Vector;
      Made          : String;
      Status        : out Pdflib.Status)
   is
      package Stream_IO renames Ada.Streams.Stream_IO;
      File : Stream_IO.File_Type;

      procedure Put (Data : Pdflib.Byte_Array) is
      begin
         Pdflib.Byte_Array'Write (Stream_IO.Stream (File), Data);
      end Put;
   begin
      Hostkit.Fs.Create_Stream (File, Stream_IO.Out_File, Made);
      Pdflib.Page_Copies.Write (First.Doc, Second.Doc, Pages, Put'Access, Status);
      Stream_IO.Close (File);
      if Status /= Pdflib.Success then
         Files.Diagnostics.Trace ("Files.Documents.Joining", Status'Image);
      end if;
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end Write_Pages;

   procedure Join
     (Paths   : Files.Types.String_Vectors.Vector;
      Target  : String;
      Work    : String;
      Stop    : not null access function return Boolean;
      Result  : out Outcome;
      Problem : out Files.Types.UString)
   is
      --  Left's pages and then Right's, as a new document at Made.
      function Pair (Left, Right, Made : String) return Outcome is
         First, Second : Source;
         Pages         : Pdflib.Page_Copies.Choice_Vectors.Vector;
         Status        : Pdflib.Status;
      begin
         Open (First, Left, Status);
         if Status /= Pdflib.Success then
            Problem := To_Unbounded_String (Left);
            return Unreadable;
         end if;
         Open (Second, Right, Status);
         if Status /= Pdflib.Success then
            Problem := To_Unbounded_String (Right);
            return Unreadable;
         end if;
         for Page in 1 .. Pdflib.Pages.Count (First.Doc) loop
            Pages.Append (Pdflib.Page_Copies.Page_Choice'(Source => 1, Page => Page, others => <>));
         end loop;
         for Page in 1 .. Pdflib.Pages.Count (Second.Doc) loop
            Pages.Append (Pdflib.Page_Copies.Page_Choice'(Source => 2, Page => Page, others => <>));
         end loop;
         Write_Pages (First, Second, Pages, Made, Status);
         return (if Status = Pdflib.Success then Joined else Failed);
      end Pair;

      --  What is joined so far: the first document, then what was made.
      Done : Unbounded_String := Paths.First_Element;
   begin
      Problem := Null_Unbounded_String;
      for Index in Paths.First_Index + 1 .. Paths.Last_Index loop
         if Stop.all then
            Result := Stopped;
            return;
         end if;
         declare
            Made : constant String :=
              (if Index = Paths.Last_Index then Target
               else Hostkit.Fs.Join (Work, "joined" & Integer'Image (-Index) & ".pdf"));
         begin
            Result := Pair (To_String (Done), To_String (Paths (Index)), Made);
            exit when Result /= Joined;
            Done := To_Unbounded_String (Made);
         end;
      end loop;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Documents.Joining");
         Result := Failed;
   end Join;

   procedure Take
     (Path   : String;
      Choice : Files.Prompts.Page_Choice;
      Folder : String;
      Stem   : String;
      Stop   : not null access function return Boolean;
      Made   : out Files.Types.String_Vectors.Vector;
      Result : out Outcome)
   is
      use type Files.Prompts.Page_Choice_Kind;
      Document : Source;
      Status   : Pdflib.Status;
      Count    : Natural;

      function Plain (Value : Natural) return String is (Files.Text_Basics.Natural_Text (Value));

      --  The range's last page there is.
      function Last_Of (Part : Files.Prompts.Page_Range) return Natural is
        (if Part.Last = 0 then Count else Natural'Min (Part.Last, Count));

      function Label_Of (Part : Files.Prompts.Page_Range) return String is
        (if Last_Of (Part) = Part.First then Plain (Part.First)
         else Plain (Part.First) & "-" & Plain (Last_Of (Part)));

      --  One document of Parts, unless there is one of that name already:
      --  then the same pages were asked for twice.
      procedure Make (Parts : Files.Prompts.Page_Range_Vectors.Vector; Label : String) is
         Name   : constant Unbounded_String := To_Unbounded_String (Stem & " (" & Label & ").pdf");
         Pages  : Pdflib.Page_Copies.Choice_Vectors.Vector;
         Chosen : Page_Sets.Set;
      begin
         if Made.Contains (Name) then
            return;
         end if;
         for Part of Parts loop
            for Page in Part.First .. Last_Of (Part) loop
               if not Chosen.Contains (Page) then
                  Chosen.Insert (Page);
                  Pages.Append (Pdflib.Page_Copies.Page_Choice'(Source => 1, Page => Page, others => <>));
               end if;
            end loop;
         end loop;
         Write_Pages (Document, Document, Pages, Hostkit.Fs.Join (Folder, To_String (Name)), Status);
         if Status = Pdflib.Success then
            Made.Append (Name);
         else
            Result := Failed;
         end if;
      end Make;

      --  All ranges in words; the first alone where that is long.
      function All_Labels return String is
         Most : constant := 60;
         Text : Unbounded_String;
      begin
         for Part of Choice.Ranges loop
            Append (Text, (if Length (Text) = 0 then "" else ", ") & Label_Of (Part));
         end loop;
         return
           (if Length (Text) <= Most then To_String (Text)
            else Label_Of (Choice.Ranges.First_Element) & ", ...");
      end All_Labels;
   begin
      Made.Clear;
      Result := Joined;
      Open (Document, Path, Status);
      if Status /= Pdflib.Success then
         Result := Unreadable;
         return;
      end if;
      Count := Pdflib.Pages.Count (Document.Doc);
      if Count = 0 or else (for some Part of Choice.Ranges => Part.First > Count) then
         Result := No_Such_Page;
         return;
      end if;
      case Choice.Kind is
         when Files.Prompts.No_Pages =>
            Result := Failed;
         when Files.Prompts.One_Document =>
            Make (Choice.Ranges, All_Labels);
         when Files.Prompts.Each_Part | Files.Prompts.Each_Page =>
            for Index in 1 .. (if Choice.Kind = Files.Prompts.Each_Page then Count
                               else Natural (Choice.Ranges.Length))
            loop
               if Stop.all then
                  Result := Stopped;
                  return;
               end if;
               if Choice.Kind = Files.Prompts.Each_Page then
                  --  "report (007).pdf", so that names sort as pages do.
                  Make ([Files.Prompts.Page_Range'(Index, Index)],
                        [1 .. Plain (Count)'Length - Plain (Index)'Length => '0'] & Plain (Index));
               else
                  Make ([Choice.Ranges (Index)], Label_Of (Choice.Ranges (Index)));
               end if;
               exit when Result /= Joined;
            end loop;
      end case;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Documents.Joining");
         Result := Failed;
   end Take;

end Files.Documents.Joining;

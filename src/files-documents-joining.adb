with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Hostkit.Fs;
with Pdflib;
with Files.Documents.Held_Files;
with Pdflib.Contexts;
with Pdflib.Documents;
with Pdflib.Limits;
with Pdflib.Page_Copies;
with Pdflib.Pages;

package body Files.Documents.Joining is
   use Ada.Strings.Unbounded;
   use type Pdflib.Status;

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

   procedure Join
     (Paths   : Files.Types.String_Vectors.Vector;
      Target  : String;
      Work    : String;
      Stop    : not null access function return Boolean;
      Result  : out Outcome;
      Problem : out Files.Types.UString)
   is
      package Stream_IO renames Ada.Streams.Stream_IO;

      --  Left's pages and then Right's, as a new document at Made.
      function Pair (Left, Right, Made : String) return Outcome is
         First, Second : Source;
         Pages         : Pdflib.Page_Copies.Choice_Vectors.Vector;
         Status        : Pdflib.Status;
         File          : Stream_IO.File_Type;

         procedure Put (Data : Pdflib.Byte_Array) is
         begin
            Pdflib.Byte_Array'Write (Stream_IO.Stream (File), Data);
         end Put;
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
         Hostkit.Fs.Create_Stream (File, Stream_IO.Out_File, Made);
         Pdflib.Page_Copies.Write (First.Doc, Second.Doc, Pages, Put'Access, Status);
         Stream_IO.Close (File);
         if Status /= Pdflib.Success then
            Files.Diagnostics.Trace ("Files.Documents.Joining", Status'Image);
         end if;
         return (if Status = Pdflib.Success then Joined else Failed);
      exception
         when others =>
            if Stream_IO.Is_Open (File) then
               Stream_IO.Close (File);
            end if;
            raise;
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

end Files.Documents.Joining;

with Ada.Directories;
with Ada.Streams.Stream_IO;

with Files.Diagnostics;
with Files.File_Identities;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;

with Hostkit;
with Hostkit.Fs;
with Hostkit.Metadata_Copy;
with Hostkit.Process;

package body Files.Diffing is

   use Ada.Strings.Unbounded;
   package Stream_IO renames Ada.Streams.Stream_IO;

   function Other (Which : Side) return Side is (if Which = Left_Side then Right_Side else Left_Side);

   --  How many copies Undo can take back.
   Max_History : constant := 200;

   function Start_Window (Left : String; Right : String) return Boolean is
      Arguments : Hostkit.String_Vectors.Vector;
   begin
      Arguments.Append (To_Unbounded_String (Window_Option));
      Arguments.Append (To_Unbounded_String (Left));
      Arguments.Append (To_Unbounded_String (Right));
      return Hostkit.Process.Launch (Hostkit.Fs.Own_Program, Arguments);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Diffing");
         return False;
   end Start_Window;

   function Read
     (Path : String;
      Text : out Ada.Strings.Unbounded.Unbounded_String)
      return Read_Status
   is
      use Ada.Streams;
      use type Ada.Directories.File_Size;
      File : Stream_IO.File_Type;
   begin
      Text := Null_Unbounded_String;
      if not Files.IO.Fs_Primitives.File_Exists (Path) then
         return Unreadable;
      elsif Files.IO.Fs_Primitives.Size (Path) > Max_Bytes then
         return Too_Large;
      end if;
      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Path);
      declare
         Size   : constant Natural := Natural (Stream_IO.Size (File));
         Buffer : Stream_Element_Array (1 .. Stream_Element_Offset (Natural'Max (Size, 1)));
         Last   : Stream_Element_Offset := 0;
         Result : String (1 .. Size);
      begin
         if Size > 0 then
            Stream_IO.Read (File, Buffer, Last);
         end if;
         Stream_IO.Close (File);
         for Index in 1 .. Natural (Last) loop
            Result (Index) := Character'Val (Buffer (Stream_Element_Offset (Index)));
         end loop;
         if (for some C of Result (1 .. Natural (Last)) => C = ASCII.NUL) then
            return Not_Text;
         end if;
         Text := To_Unbounded_String (Result (1 .. Natural (Last)));
         return Read_As_Text;
      end;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Diffing");
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         return Unreadable;
   end Read;

   --  The file Path leads to: a link's target, which is what is read and
   --  written; "" when it leads nowhere.
   function File_Behind (Path : String) return String is
   begin
      return Files.IO.Fs_Primitives.Real_Name (Path);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Diffing");
         return "";
   end File_Behind;

   function Revision_Of (Path : String) return String is
      Target : constant String := File_Behind (Path);
   begin
      return (if Target = "" then "" else Files.File_Identities.Revision (Target, Include_Change_Time => False));
   end Revision_Of;

   function Save (Path : String; Text : String) return Boolean is
      Target : constant String := File_Behind (Path);

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         String'Write (Stream, Text);
      end Write;

      --  Write into the file itself, made when it is not there.
      procedure Write_In_Place (New_File : Boolean) is
         File : Stream_IO.File_Type;
      begin
         if New_File then
            Hostkit.Fs.Create_Stream (File, Stream_IO.Out_File, Target);
         else
            Hostkit.Fs.Open_Stream (File, Stream_IO.Out_File, Target);
         end if;
         String'Write (Stream_IO.Stream (File), Text);
         Stream_IO.Close (File);
      exception
         when others =>
            if Stream_IO.Is_Open (File) then
               Stream_IO.Close (File);
            end if;
            raise;
      end Write_In_Place;

      Temporary : Unbounded_String;
      Identity  : Unbounded_String;
   begin
      if Target = "" then
         return False;
      elsif Files.IO.Fs_Primitives.Entry_Is_Absent (Target) then
         Write_In_Place (New_File => True);
         return True;
      end if;
      Files.IO.Durable_Writes.Write_Private_Temporary (Target, Write'Access, Temporary, Identity);
      declare
         Metadata : Hostkit.Metadata_Copy.Snapshot := Hostkit.Metadata_Copy.Capture (Target);
         Times    : Hostkit.Metadata_Copy.Entry_Times;
         Saved    : Boolean;
      begin
         --  The new file stands in for the old one: its mode, owner, access
         --  list and attributes, with the time it was written.
         if Hostkit.Metadata_Copy.Is_Available (Metadata)
           and then Hostkit.Metadata_Copy.Capture_Times (To_String (Temporary), Times)
         then
            Hostkit.Metadata_Copy.Set_Times (Metadata, Times);
            if Hostkit.Metadata_Copy.Apply (Metadata, To_String (Temporary), Preserve_Ownership => True) then
               Saved :=
                 Files.IO.Durable_Writes.Published
                   (Files.IO.Durable_Writes.Publish (To_String (Temporary), Target));
               if not Saved then
                  Files.IO.Durable_Writes.Remove_Owned (To_String (Temporary), To_String (Identity));
               end if;
               return Saved;
            end if;
         end if;
         --  What cannot be given to another file (another user's file this
         --  one may write to) stays with the file when it is written itself.
         Files.IO.Durable_Writes.Remove_Owned (To_String (Temporary), To_String (Identity));
         Write_In_Place (New_File => False);
         return True;
      end;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Diffing");
         if Length (Temporary) > 0 then
            Files.IO.Durable_Writes.Remove_Owned (To_String (Temporary), To_String (Identity));
         end if;
         return False;
   end Save;

   --  The changes between the two sides as they are now, and their rows.
   procedure Compare (Doc : in out Document) is
      Edits : constant Difflib.Edit_Span_Vectors.Vector :=
        (if Doc.Ignore_Whitespace
         then Difflib.Diff_Edits
                (Difflib.Normalize_Lines (Doc.Lines (Left_Side), Difflib.Whitespace_Ignore_All_Space),
                 Difflib.Normalize_Lines (Doc.Lines (Right_Side), Difflib.Whitespace_Ignore_All_Space),
                 Difflib.Diff_Algorithm_Myers,
                 Indent_Heuristic => True,
                 Base_Raw         => Doc.Lines (Left_Side),
                 Variant_Raw      => Doc.Lines (Right_Side))
         else Difflib.Diff_Edits
                (Doc.Lines (Left_Side), Doc.Lines (Right_Side), Difflib.Diff_Algorithm_Myers,
                 Indent_Heuristic => True));
   begin
      Doc.Changes.Clear;
      for Edit of Edits loop
         Doc.Changes.Append
           (Guikit.Diff_View.Change'
              (Left_First  => Edit.Base_First,
               Left_After  => Edit.Base_After,
               Right_First => Edit.Variant_First,
               Right_After => Edit.Variant_After));
      end loop;
      Doc.Rows :=
        Guikit.Diff_View.Rows_Of
          (Natural (Doc.Lines (Left_Side).Length), Natural (Doc.Lines (Right_Side).Length), Doc.Changes);
   end Compare;

   procedure Set_Texts
     (Doc   : out Document;
      Left  : String;
      Right : String) is
   begin
      Doc.Lines (Left_Side) := Difflib.Split_Lines (Left);
      Doc.Lines (Right_Side) := Difflib.Split_Lines (Right);
      Doc.Modified := [others => False];
      Doc.History.Clear;
      Compare (Doc);
   end Set_Texts;

   procedure Set_Ignore_Whitespace (Doc : in out Document; Ignore : Boolean) is
   begin
      if Doc.Ignore_Whitespace /= Ignore then
         Doc.Ignore_Whitespace := Ignore;
         Compare (Doc);
      end if;
   end Set_Ignore_Whitespace;

   function Same_Text (Doc : Document) return Boolean is
      use type Difflib.Line_Vectors.Vector;
   begin
      return Doc.Lines (Left_Side) = Doc.Lines (Right_Side);
   end Same_Text;

   function Line
     (Doc   : Document;
      Which : Side;
      Index : Positive)
      return String is
     (if Index <= Natural (Doc.Lines (Which).Length) then Doc.Lines (Which).Element (Index - 1) else "");

   function Text_Of (Doc : Document; Which : Side) return String is
      Result : Unbounded_String;
   begin
      for Item of Doc.Lines (Which) loop
         Append (Result, Item);
      end loop;
      return To_String (Result);
   end Text_Of;

   procedure Copy_Change
     (Doc    : in out Document;
      Change : Positive;
      To     : Side) is
   begin
      if Change > Natural (Doc.Changes.Length) then
         return;
      end if;
      declare
         Item        : constant Guikit.Diff_View.Change := Doc.Changes.Element (Change);
         From        : constant Side := Other (To);
         --  0-based half-open ranges on each side.
         From_First  : constant Natural := (if From = Left_Side then Item.Left_First else Item.Right_First);
         From_After  : constant Natural := (if From = Left_Side then Item.Left_After else Item.Right_After);
         To_First    : constant Natural := (if To = Left_Side then Item.Left_First else Item.Right_First);
         To_After    : constant Natural := (if To = Left_Side then Item.Left_After else Item.Right_After);
         Result      : Difflib.Line_Vectors.Vector;
         Target      : Difflib.Line_Vectors.Vector renames Doc.Lines (To);
      begin
         if Natural (Doc.History.Length) >= Max_History then
            Doc.History.Delete_First;
         end if;
         Doc.History.Append (Earlier'(Lines => Doc.Lines, Modified => Doc.Modified));
         for Index in 0 .. To_First - 1 loop
            Result.Append (Target.Element (Index));
         end loop;
         for Index in From_First .. From_After - 1 loop
            Result.Append (Doc.Lines (From).Element (Index));
         end loop;
         for Index in To_After .. Natural (Target.Length) - 1 loop
            Result.Append (Target.Element (Index));
         end loop;
         --  Only a text's last line may lack its line end: one moved into
         --  the middle, or one that others now follow, is given it.
         for Index in 0 .. Natural (Result.Length) - 2 loop
            declare
               Content : constant String := Result.Element (Index);
            begin
               if Content'Length = 0 or else Content (Content'Last) /= ASCII.LF then
                  Result.Replace_Element (Index, Content & ASCII.LF);
               end if;
            end;
         end loop;
         Target := Result;
         Doc.Modified (To) := True;
         Compare (Doc);
      end;
   end Copy_Change;

   function Undo (Doc : in out Document) return Boolean is
   begin
      if Doc.History.Is_Empty then
         return False;
      end if;
      Doc.Lines := Doc.History.Last_Element.Lines;
      Doc.Modified := Doc.History.Last_Element.Modified;
      Doc.History.Delete_Last;
      Compare (Doc);
      return True;
   end Undo;

   procedure Mark_Saved (Doc : in out Document; Which : Side) is
   begin
      Doc.Modified (Which) := False;
      --  What Undo returns to differs from the file again.
      for Item of Doc.History loop
         Item.Modified (Which) := True;
      end loop;
   end Mark_Saved;

   function Neighbour
     (Doc     : Document;
      Current : Natural;
      Forward : Boolean)
      return Natural
   is
      Count : constant Natural := Natural (Doc.Changes.Length);
   begin
      if Count = 0 then
         return 0;
      elsif Forward then
         return Natural'Min (Count, Current + 1);
      else
         return Natural'Max (1, (if Current > 1 then Current - 1 else 1));
      end if;
   end Neighbour;

end Files.Diffing;

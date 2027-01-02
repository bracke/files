with Ada.Real_Time;
with Ada.Command_Line;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;

with Hostkit;
with Hostkit.Fs;
with Hostkit.Process;

with Files.Diagnostics;
with Files.Documents;
with Files.IO.Fs_Primitives;
with Files.Localization;
with Files.Name_Parts;
with Files.Resources;
with Files.Text_Extraction.Unpacking;
with Files.Timing;

package body Files.Extracting is

   use Ada.Strings.Unbounded;
   package Stream_IO renames Ada.Streams.Stream_IO;

   Extract_Option : constant String := "--files-extract-text";

   --  What lies in the work's folder: the files to read, which is there as
   --  long as the text is wanted; the folder shown; the text as it grows; and
   --  a folder archives are unpacked in.
   Request_Name : constant String := "request";
   Shown_Name   : constant String := "text";
   Growing_Name : constant String := "growing";
   Scratch_Name : constant String := "scratch";
   Text_Name    : constant String := "Extracted text.md";
   Held_Name    : constant String := "Folder comparison.md";

   function Part (Work, Name : String) return String is (Hostkit.Fs.Join (Work, Name));

   function Text_Folder (Work : String) return String is (Part (Work, Shown_Name));

   function Text_File (Work : String) return String is (Part (Text_Folder (Work), Text_Name));

   procedure Write (File : Stream_IO.File_Type; Text : String) is
   begin
      --  As its bytes stand, and so none is turned into another.
      String'Write (Stream_IO.Stream (File), Text);
   end Write;

   procedure Write_New (Path : String; Text : String) is
      File : Stream_IO.File_Type;
   begin
      Hostkit.Fs.Create_Stream (File, Path => Path);
      Write (File, Text);
      Stream_IO.Close (File);
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end Write_New;

   function Prepared (Sources : Source_List) return String is
      Work    : constant String := Hostkit.Fs.Create_Temporary_Directory ("files-text");
      Request : Unbounded_String;
   begin
      if Work = "" then
         return "";
      end if;
      for Item of Sources loop
         Append (Request, Item.Path & ASCII.NUL & Item.Filetype & ASCII.NUL);
      end loop;
      Files.IO.Fs_Primitives.Create_Directory (Text_Folder (Work));
      Files.IO.Fs_Primitives.Create_Directory (Part (Work, Scratch_Name));
      Write_New (Text_File (Work), Title & ASCII.LF);
      Write_New (Part (Work, Request_Name), To_String (Request));
      return Work;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Extracting");
         Discard (Work);
         return "";
   end Prepared;

   function Holding (Text : Unbounded_String) return String is
      Work : constant String := Hostkit.Fs.Create_Temporary_Directory ("files-text");
      File : Stream_IO.File_Type;
      Piece : constant := 65_536;
      From : Positive := 1;
   begin
      if Work = "" then
         return "";
      end if;
      Files.IO.Fs_Primitives.Create_Directory (Text_Folder (Work));
      Hostkit.Fs.Create_Stream (File, Path => Part (Text_Folder (Work), Held_Name));
      --  A piece at a time: a long text does not fit the stack.
      while From <= Length (Text) loop
         Write (File, Slice (Text, From, Natural'Min (Length (Text), From + Piece - 1)));
         From := From + Piece;
      end loop;
      Stream_IO.Close (File);
      return Work;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Extracting");
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         if Work /= "" then
            Discard (Work);
         end if;
         return "";
   end Holding;

   function Title_Key (Work : String) return String is
     (if Files.IO.Fs_Primitives.File_Exists (Part (Text_Folder (Work), Held_Name)) then "compare_folders.title"
      else "extract_text.title");

   function Start (Sources : Source_List) return String is
      Work      : constant String := Prepared (Sources);
      Arguments : Hostkit.String_Vectors.Vector;
   begin
      if Work = "" then
         return "";
      end if;
      Arguments.Append (To_Unbounded_String (Extract_Option));
      Arguments.Append (To_Unbounded_String (Work));
      if Hostkit.Process.Launch (Hostkit.Fs.Own_Program, Arguments) then
         return Work;
      end if;
      Discard (Work);
      return "";
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Extracting");
         if Work /= "" then
            Discard (Work);
         end if;
         return "";
   end Start;

   procedure Discard (Work : String) is
      Removed : Hostkit.Fs.Delete_Tree_Outcome with Unreferenced;
   begin
      --  The request first: a run at work then stops, and removes what it
      --  still held open here.
      Files.IO.Fs_Primitives.Delete_File (Part (Work, Request_Name));
      Removed := Hostkit.Fs.Delete_Tree_No_Follow (Work);
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Extracting");
   end Discard;

   --  The text of a small file, or the first bytes of a large one.
   function Head_Of (Path : String; Most : Natural := Natural'Last) return String is
      File : Stream_IO.File_Type;
   begin
      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Path);
      declare
         Result : String
           (1 .. Natural (Stream_IO.Count'Min (Stream_IO.Size (File), Stream_IO.Count (Most))));
      begin
         String'Read (Stream_IO.Stream (File), Result);
         Stream_IO.Close (File);
         return Result;
      end;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Extracting");
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         return "";
   end Head_Of;

   procedure Extract (Work : String; Tables : Files.Text_Extraction.Character_Tables) is
      Request : constant String := Part (Work, Request_Name);
      Growing : constant String := Part (Work, Growing_Name);

      File    : Stream_IO.File_Type;
      --  Whether the text is still wanted, asked of the disk now and then.
      Wanted  : Boolean := True;
      Asked   : Ada.Real_Time.Time := Ada.Real_Time.Clock;
      --  The text is shown again after a pause that grows with it, as each
      --  time it is written and read whole.
      Pause   : Duration := 0.5;
      Shown   : Ada.Real_Time.Time := Ada.Real_Time.Clock;
      --  The name of the file being read, and whether it gave any text.
      Name    : Unbounded_String;
      Any     : Boolean := False;

      procedure Note (Key : String) is
      begin
         Write (File, "*" & Files.Localization.Text (Key) & "*" & ASCII.LF);
      end Note;

      --  Put the text so far in the place of the one shown.
      procedure Show (At_End : Boolean) is
         Next : constant String := Part (Work, "next");
         Copy : Stream_IO.File_Type;
         From : Stream_IO.File_Type;
      begin
         Stream_IO.Flush (File);
         Hostkit.Fs.Create_Stream (Copy, Path => Next);
         Hostkit.Fs.Open_Stream (From, Stream_IO.In_File, Growing);
         declare
            Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
            Last   : Ada.Streams.Stream_Element_Offset;
            use type Ada.Streams.Stream_Element_Offset;
         begin
            loop
               Stream_IO.Read (From, Buffer, Last);
               exit when Last < Buffer'First;
               Stream_IO.Write (Copy, Buffer (1 .. Last));
            end loop;
         end;
         if not At_End then
            Write
              (Copy, ASCII.LF & "*" & Files.Localization.Text ("extract_text.reading", "name", To_String (Name)) & "*"
               & ASCII.LF);
         end if;
         Stream_IO.Close (From);
         Stream_IO.Close (Copy);
         if not Hostkit.Fs.Replace_File (Next, Text_File (Work)) and then At_End then
            --  Something reads the one shown just now.
            delay 0.5;
            if not Hostkit.Fs.Replace_File (Next, Text_File (Work)) then
               Files.Diagnostics.Trace ("Files.Extracting", "text_not_replaced");
            end if;
         end if;
      end Show;

      function Go_On return Boolean is
         Now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      begin
         if Wanted and then Files.Timing.Elapsed (Now, Asked, Ada.Real_Time.Milliseconds (250)) then
            Asked := Now;
            Wanted := Files.IO.Fs_Primitives.File_Exists (Request);
            if Wanted and then Files.Timing.Elapsed (Now, Shown, Ada.Real_Time.To_Time_Span (Pause)) then
               Show (At_End => False);
               Shown := Ada.Real_Time.Clock;
               Pause :=
                 Duration'Min
                   (30.0, Duration'Max (Pause * 1.5, 10 * Files.Timing.Time_Since (Shown, Since => Now)));
            end if;
         end if;
         return Wanted;
      end Go_On;

      procedure Put (Text : String) is
      begin
         Any := True;
         --  A piece may be as long as the file: no copy of it is made.
         Write (File, Text);
         Write (File, [1 => ASCII.LF]);
      end Put;

      function Put_Page (Page : Positive; Text : String) return Boolean is
         pragma Unreferenced (Page);
      begin
         if Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both) /= "" then
            Put (Text);
         end if;
         return Go_On;
      end Put_Page;

      procedure Read (Path : String; Filetype : String) is
         Missed : Files.Text_Extraction.Unpacking.Shortfall;
         Is_Pdf : Boolean := False;
      begin
         Name := To_Unbounded_String (Files.Name_Parts.Leaf_Of (Path));
         Any := False;
         Write
           (File,
            ASCII.LF & "## " & To_String (Name) & (if Filetype = "" then "" else " (" & Filetype & ")") & ASCII.LF);
         if Ada.Strings.Fixed.Index (Head_Of (Path, Most => 1_024), "%PDF-") > 0 then
            Files.Documents.Read_Pages (Path, Put_Page'Access, Is_Pdf);
         end if;
         if Wanted then
            Files.Text_Extraction.Unpacking.Read
              (Tables, Path, Part (Work, Scratch_Name), Put'Access, Go_On'Access, Missed,
               Skip_Page_Code => Is_Pdf and then Any);
         end if;
         if Missed.Enciphered then
            Note ("extract_text.enciphered");
         end if;
         if Missed.Cut_Short then
            Note ("extract_text.cut_short");
         end if;
         if Missed.Unreadable then
            Note ("extract_text.unreadable");
         elsif not Any and then not Missed.Enciphered then
            Note ("extract_text.none");
         end if;
      end Read;

      Sources : constant String := Head_Of (Request);
      From    : Positive := Sources'First;

      function Next_Word return String is
         Stop : constant Natural := Ada.Strings.Fixed.Index (Sources (From .. Sources'Last), [1 => ASCII.NUL]);
         Word : constant String := Sources (From .. (if Stop = 0 then Sources'Last else Stop - 1));
      begin
         From := (if Stop = 0 then Sources'Last else Stop) + 1;
         return Word;
      end Next_Word;
   begin
      Hostkit.Fs.Create_Stream (File, Path => Growing);
      Write (File, Title & ASCII.LF);
      while From <= Sources'Last and then Wanted loop
         declare
            Path     : constant String := Next_Word;
            Filetype : constant String := Next_Word;
         begin
            Read (Path, Filetype);
         end;
      end loop;
      if Wanted and then Files.IO.Fs_Primitives.File_Exists (Request) then
         Show (At_End => True);
      end if;
      Stream_IO.Close (File);
      Files.IO.Fs_Primitives.Delete_File (Growing);
      if not Files.IO.Fs_Primitives.File_Exists (Request) then
         Discard (Work);
      end if;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Extracting");
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         if not Files.IO.Fs_Primitives.File_Exists (Request) then
            Discard (Work);
         end if;
   end Extract;

   function Run_If_Requested return Boolean is
      Tables : Files.Text_Extraction.Character_Tables;
      Loaded : Boolean;
   begin
      if Ada.Command_Line.Argument_Count /= 2 or else Ada.Command_Line.Argument (1) /= Extract_Option then
         return False;
      end if;
      Files.Text_Extraction.Load (Tables, Files.Resources.Share_Path ("files/text-encodings.data"), Loaded);
      if Loaded then
         Extract (Ada.Command_Line.Argument (2), Tables);
      else
         Files.Diagnostics.Trace ("Files.Extracting", "character_tables_unread");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
      return True;
   end Run_If_Requested;

end Files.Extracting;

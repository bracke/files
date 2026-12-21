with Ada.Directories;
with Ada.Streams;
with Ada.Strings.Unbounded;

with Files.Diagnostics;
with Files.IO.Capped_Files;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;
with Files.Text_Basics;
with Hostkit.Fs;

package body Files.Session is

   use Ada.Strings.Unbounded;

   --  A session names a few folders: far below this.
   Max_Session_Bytes : constant := 64 * 1024;

   LF : constant Character := ASCII.LF;

   function Path_For (Settings_Path : String) return String is
     (if Settings_Path = "" then ""
      else Hostkit.Fs.Join (Files.IO.Fs_Primitives.Parent_Directory (Settings_Path), "session.conf"));

   function Kept (Path : Unbounded_String) return Boolean is
     (Length (Path) > 0 and then Index (Path, String'(1 => LF)) = 0 and then Index (Path, String'(1 => ASCII.CR)) = 0);

   function Text_Of (Tabs : Saved_Tabs) return String is
      Text   : Unbounded_String;
      Shown  : Natural := 0;
      Before : Natural := 0;
   begin
      for Index in Tabs.Paths.First_Index .. Tabs.Paths.Last_Index loop
         if Kept (Tabs.Paths (Index)) then
            Before := Before + 1;
            if Index = Tabs.Active then
               Shown := Before;
            end if;
            Append (Text, "tab=" & Tabs.Paths (Index) & LF);
         end if;
      end loop;
      return "active=" & Files.Text_Basics.Natural_Text (Natural'Max (1, Shown)) & LF & To_String (Text);
   end Text_Of;

   function Parse (Text : String) return Saved_Tabs is
      Result : Saved_Tabs;
      Shown  : Natural := 1;
      First  : Positive := Text'First;
   begin
      while First <= Text'Last loop
         declare
            Last : Natural := First;
         begin
            while Last <= Text'Last and then Text (Last) /= LF loop
               Last := Last + 1;
            end loop;
            declare
               --  A line ending in CR LF (a file edited elsewhere) loses its CR.
               Stop : constant Natural := (if Last - 1 >= First and then Text (Last - 1) = ASCII.CR then Last - 2
                                           else Last - 1);
               Line : constant String := Text (First .. Stop);
            begin
               if Line'Length > 4 and then Line (Line'First .. Line'First + 3) = "tab=" then
                  Result.Paths.Append (To_Unbounded_String (Line (Line'First + 4 .. Line'Last)));
               elsif Line'Length > 7 and then Line (Line'First .. Line'First + 6) = "active=" then
                  begin
                     Shown := Natural'Value (Line (Line'First + 7 .. Line'Last));
                  exception
                     when Constraint_Error =>
                        --  Not a number: the first tab is shown.
                        Shown := 1;
                  end;
               end if;
            end;
            First := Last + 1;
         end;
      end loop;
      Result.Active := (if Shown in 1 .. Natural (Result.Paths.Length) then Shown else 1);
      return Result;
   end Parse;

   procedure Save (Settings_Path : String; Tabs : Saved_Tabs) is
      Target : constant String := Path_For (Settings_Path);
      Text   : constant String := Text_Of (Tabs);

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         String'Write (Stream, Text);
      end Write;
   begin
      if Target = "" then
         return;
      end if;
      if not Files.IO.Durable_Writes.Published (Files.IO.Durable_Writes.Write_And_Publish (Target, Write'Access)) then
         Files.Diagnostics.Trace ("Files.Session", "session=not-saved");
      end if;
   exception
      when Failure : others =>
         --  A folder that cannot be written: the tabs are not kept, nothing else is lost.
         Files.Diagnostics.Note (Failure, "Files.Session");
   end Save;

   function Load (Settings_Path : String) return Saved_Tabs is
      Source : constant String := Path_For (Settings_Path);
      Status : Files.IO.Capped_Files.Read_Status;
      use type Files.IO.Capped_Files.Read_Status;
      use type Ada.Directories.File_Kind;
   begin
      if Source = "" or else Files.IO.Fs_Primitives.Entry_Is_Absent (Source) then
         return (others => <>);
      end if;
      declare
         Text   : constant String :=
           Files.IO.Capped_Files.Read_Capped (Source, Max_Session_Bytes, Files.IO.Capped_Files.Follow_Links, Status);
         Read   : constant Saved_Tabs := (if Status = Files.IO.Capped_Files.Read_Complete then Parse (Text)
                                          else (others => <>));
         Result : Saved_Tabs;
      begin
         for Index in Read.Paths.First_Index .. Read.Paths.Last_Index loop
            declare
               Path : constant String := To_String (Read.Paths (Index));
            begin
               if not Files.IO.Fs_Primitives.Entry_Is_Absent (Path)
                 and then Files.IO.Fs_Primitives.Kind (Path) = Ada.Directories.Directory
               then
                  Result.Paths.Append (Read.Paths (Index));
                  if Index = Read.Active then
                     Result.Active := Natural (Result.Paths.Length);
                  end if;
               end if;
            end;
         end loop;
         return Result;
      end;
   exception
      when Failure : others =>
         --  Unreadable: files starts as with no session.
         Files.Diagnostics.Note (Failure, "Files.Session");
         return (others => <>);
   end Load;

end Files.Session;

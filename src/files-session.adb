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
   Max_Session_Bytes : constant := 256 * 1024;

   LF : constant Character := ASCII.LF;

   function Path_For (Settings_Path : String) return String is
     (if Settings_Path = "" then ""
      else Hostkit.Fs.Join (Files.IO.Fs_Primitives.Parent_Directory (Settings_Path), "session.conf"));

   function Kept (Path : Unbounded_String) return Boolean is
     (Length (Path) > 0
      and then Index (Path, String'(1 => LF)) = 0
      and then Index (Path, String'(1 => ASCII.CR)) = 0);

   function Worth_Restoring (Windows : Window_Vectors.Vector) return Boolean is
     (Natural (Windows.Length) >= 2
      or else (Natural (Windows.Length) = 1 and then Natural (Windows.First_Element.Paths.Length) >= 2));

   function Text_Of (Windows : Window_Vectors.Vector) return String is
      Text : Unbounded_String;
   begin
      for Window of Windows loop
         declare
            Tabs   : Unbounded_String;
            Shown  : Natural := 0;
            Before : Natural := 0;
         begin
            for Index in Window.Paths.First_Index .. Window.Paths.Last_Index loop
               if Kept (Window.Paths (Index)) then
                  Before := Before + 1;
                  if Index = Window.Active then
                     Shown := Before;
                  end if;
                  Append (Tabs, "tab=" & Window.Paths (Index) & LF);
               end if;
            end loop;
            if Before > 0 then
               Append (Text, "window" & LF & "active=" & Files.Text_Basics.Natural_Text (Natural'Max (1, Shown)) & LF);
               Append (Text, Tabs);
            end if;
         end;
      end loop;
      return To_String (Text);
   end Text_Of;

   function Parse (Text : String) return Window_Vectors.Vector is
      Result  : Window_Vectors.Vector;
      Current : Saved_Tabs;
      Shown   : Natural := 1;
      First   : Positive := Text'First;

      --  The window read so far, when it named a tab.
      procedure Finish is
      begin
         if not Current.Paths.Is_Empty then
            Current.Active := (if Shown in 1 .. Natural (Current.Paths.Length) then Shown else 1);
            Result.Append (Current);
         end if;
         Current := (others => <>);
         Shown := 1;
      end Finish;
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
               Stop : constant Natural :=
                 (if Last - 1 >= First and then Text (Last - 1) = ASCII.CR then Last - 2 else Last - 1);
               Line : constant String := Text (First .. Stop);
            begin
               if Line = "window" then
                  Finish;
               elsif Line'Length > 4 and then Line (Line'First .. Line'First + 3) = "tab=" then
                  Current.Paths.Append (To_Unbounded_String (Line (Line'First + 4 .. Line'Last)));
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
      Finish;
      return Result;
   end Parse;

   procedure Save (Settings_Path : String; Windows : Window_Vectors.Vector) is
      Target : constant String := Path_For (Settings_Path);
      Text   : constant String := Text_Of (Windows);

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

   function Take (Settings_Path : String) return Window_Vectors.Vector is
      Source : constant String := Path_For (Settings_Path);
      Status : Files.IO.Capped_Files.Read_Status;
      Result : Window_Vectors.Vector;
      use type Files.IO.Capped_Files.Read_Status;
      use type Ada.Directories.File_Kind;
   begin
      if Source = "" or else Files.IO.Fs_Primitives.Entry_Is_Absent (Source) then
         return Result;
      end if;
      declare
         Text : constant String :=
           Files.IO.Capped_Files.Read_Capped (Source, Max_Session_Bytes, Files.IO.Capped_Files.Follow_Links, Status);
         Read : constant Window_Vectors.Vector :=
           (if Status = Files.IO.Capped_Files.Read_Complete then Parse (Text) else Window_Vectors.Empty_Vector);
      begin
         --  Taken: a files started while this one runs opens as a plain
         --  start; this one's end writes it again.
         if Files.IO.Fs_Primitives.Kind (Source) = Ada.Directories.Ordinary_File then
            Files.IO.Fs_Primitives.Delete_File (Source);
         end if;
         for Window of Read loop
            declare
               Left : Saved_Tabs;
            begin
               for Index in Window.Paths.First_Index .. Window.Paths.Last_Index loop
                  declare
                     Path : constant String := To_String (Window.Paths (Index));
                  begin
                     if not Files.IO.Fs_Primitives.Entry_Is_Absent (Path)
                       and then Files.IO.Fs_Primitives.Kind (Path) = Ada.Directories.Directory
                     then
                        Left.Paths.Append (Window.Paths (Index));
                        if Index = Window.Active then
                           Left.Active := Natural (Left.Paths.Length);
                        end if;
                     end if;
                  end;
               end loop;
               if not Left.Paths.Is_Empty then
                  Result.Append (Left);
               end if;
            end;
         end loop;
         return Result;
      end;
   exception
      when Failure : others =>
         --  Unreadable or not removable: files starts as with no session.
         Files.Diagnostics.Note (Failure, "Files.Session");
         return Window_Vectors.Empty_Vector;
   end Take;

end Files.Session;

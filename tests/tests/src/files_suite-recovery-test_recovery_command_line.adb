with Files.IO.Fs_Primitives;
with Files.Recovery_CLI.Testing;
with Files.File_System.Recovery_Registry;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files.Protocol_Names;
with Ada.Text_IO;
separate (Files_Suite.Recovery)
   procedure Test_Recovery_Command_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Dest     : constant String := Join (Root, "kept.txt");
      Plain    : constant String := Join (Root, "plain.txt");
      Backup   : Files.Types.UString;
      Result   : Files.File_System.Mutation_Result;
      Failed   : Boolean;

      function Run (First : String; Second : String := "") return Boolean is
         Arguments : Files.Types.String_Vectors.Vector;
      begin
         Arguments.Append (To_Unbounded_String (First));
         if Second /= "" then
            Arguments.Append (To_Unbounded_String (Second));
         end if;
         return Files.Recovery_CLI.Testing.Run (Arguments, Failed);
      end Run;

      --  What Arguments print on standard output, and whether they failed.
      function Printed (Arguments : Files.Types.String_Vectors.Vector; Did_Fail : out Boolean) return String is
         Out_Path : constant String := Join (Root, "printed.txt");
         Output   : Ada.Text_IO.File_Type;
         Handled  : Boolean;
      begin
         Ada.Text_IO.Create (Output, Ada.Text_IO.Out_File, Out_Path);
         Ada.Text_IO.Set_Output (Output);
         begin
            Handled := Files.Recovery_CLI.Testing.Run (Arguments, Did_Fail);
         exception
            when others =>
               Ada.Text_IO.Set_Output (Ada.Text_IO.Standard_Output);
               Ada.Text_IO.Close (Output);
               raise;
         end;
         Ada.Text_IO.Set_Output (Ada.Text_IO.Standard_Output);
         Ada.Text_IO.Close (Output);
         Assert (Handled, "--list-recoveries is a recovery command");
         declare
            --  Lines as written, a carriage return a text file ends a line
            --  with on Windows dropped (the list prints any in a path as \r).
            Raw  : constant String := Project_Tools.Files.Read_Raw_File (Out_Path);
            Kept : Unbounded_String;
         begin
            for C of Raw loop
               if C /= ASCII.CR then
                  Append (Kept, C);
               end if;
            end loop;
            Ada.Directories.Delete_File (Out_Path);
            --  Closing an output file nothing was written to ends its one
            --  empty line.
            return (if To_String (Kept) = [1 => ASCII.LF] then "" else To_String (Kept));
         end;
      end Printed;

      function Listed (First : String := ""; Second : String := ""; Did_Fail : out Boolean) return String is
         Arguments : Files.Types.String_Vectors.Vector;
      begin
         Arguments.Append (To_Unbounded_String ("--list-recoveries"));
         if First /= "" then
            Arguments.Append (To_Unbounded_String (First));
         end if;
         if Second /= "" then
            Arguments.Append (To_Unbounded_String (Second));
         end if;
         return Printed (Arguments, Did_Fail);
      end Listed;

      --  The first field of the line Text prints for Original, as printed.
      function Printed_Payload (Text, Original : String) return String is
         Wanted : constant String := ASCII.HT & Files.Recovery_CLI.Testing.Escaped (Original) & ASCII.LF;
         Last   : constant Natural := Ada.Strings.Fixed.Index (Text, Wanted);
         First  : Natural;
      begin
         if Last = 0 then
            return "";
         end if;
         First := Last;
         while First > Text'First and then Text (First - 1) /= ASCII.LF loop
            First := First - 1;
         end loop;
         return Text (First .. Last - 1);
      end Printed_Payload;

      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      Write_Binary_File (Plain, "not a payload");
      Assert (not Run (Plain), "an ordinary argument is not a recovery command");
      Assert (Run ("--discard-recovery", Plain),
              "discarding a path that is not a recovery payload is refused and keeps it: handled as a command");
      Assert (Failed, "discarding a path that is not a recovery payload is refused and keeps it: refused");
      Assert (Ada.Directories.Exists (Plain),
              "discarding a path that is not a recovery payload is refused and keeps it: path kept");
      Assert (Run ("--discard-recovery") and then Failed, "a command without its argument fails");

      Write_Binary_File (Dest, "original");
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "windows");
      Result := Files.File_System.Recovery_Registry.Preserve_For_Replace (Dest, Backup);
      Assert (Result.Success and then not Ada.Directories.Exists (Dest), "the original is kept as a payload");

      --  A replace that finished but left its payload: the new file sits at
      --  the original's path. --recover refuses rather than overwrite it.
      Write_Binary_File (Dest, "newer");
      Assert (Run ("--recover", To_String (Backup)),
              "--recover onto an occupied original: handled as a command");
      Assert (Failed, "--recover onto an occupied original is refused");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Dest), "newer", "--recover onto an occupied original keeps the newer file");
      Assert (Files.File_System.Recovery_Registry.Is_Recovery_Payload (To_String (Backup)),
              "--recover onto an occupied original keeps the payload a payload");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (To_String (Backup)), "original",
         "--recover onto an occupied original keeps the payload's bytes");
      Ada.Directories.Delete_File (Dest);

      Assert (Run ("--recover", To_String (Backup)), "--recover puts the original back: handled as a command");
      Assert (not Failed, "--recover puts the original back: succeeded");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Dest), "original", "--recover puts the original back: bytes");

      Result := Files.File_System.Recovery_Registry.Preserve_For_Replace (Dest, Backup);
      Assert (Result.Success, "the restored original is kept as a payload again");
      Assert (Run ("--discard-recovery", To_String (Backup)),
              "--discard-recovery deletes the payload: handled as a command");
      Assert (not Failed, "--discard-recovery deletes the payload: succeeded");
      Assert (not Files.File_System.Recovery_Registry.Is_Recovery_Payload (To_String (Backup)),
              "--discard-recovery deletes the payload: payload gone");

      --  --list-recoveries: every registered payload once interrupted work is
      --  finished (the sweep runs first), or a folder's; a payload path in
      --  a folder whose name needs escaping prints escaped and reads back.
      declare
         Odd_Folder : constant String :=
           Join (Root, (if Hostkit.Fs.Separator = '\' then "odd folder" else "odd" & ASCII.HT & "folder"));
         Original   : constant String := Join (Odd_Folder, "listed.txt");
         Other      : constant String := Join (Root, "empty folder");
         Text       : Unbounded_String;
      begin
         Ada.Directories.Create_Directory (Odd_Folder);
         Ada.Directories.Create_Directory (Other);
         Write_Binary_File (Original, "listed");
         Result := Files.File_System.Recovery_Registry.Preserve_For_Replace (Original, Backup);
         Assert (Result.Success, "an original to list is kept as a payload");

         --  A release stopped after its first move: the payload is under
         --  release/, so the registry has none to show until a sweep puts it
         --  back. The list sweeps first, then shows it.
         declare
            Stage  : constant String := Ada.Directories.Containing_Directory (To_String (Backup));
            Holder : constant String := Join (Stage, "release");
            Marker : Hostkit.Lease_Files.Lease;
         begin
            Ada.Directories.Create_Directory (Holder);
            Ada.Directories.Rename (To_String (Backup), Join (Holder, "listed.txt"));
            Assert (Hostkit.Lease_Files.Create (Join (Stage, Files.Protocol_Names.Recovery_Releasing), Marker)
                    = Hostkit.Lease_Files.Opened, "a release marker is left");
            Hostkit.Lease_Files.Release (Marker);
            Assert (not Files.File_System.Recovery_Registry.Registered_Recovery_Payloads.Contains (Backup),
                    "a payload held by a stopped release is not registered before a sweep");
         end;
         Text := To_Unbounded_String (Listed (Did_Fail => Failed));
         Assert (not Failed, "--list-recoveries lists without failing");
         Assert (Printed_Payload (To_String (Text), Original) /= "",
                 "the list finishes the stopped release first and shows its payload: " & To_String (Text));
         Files_Suite.Support.Assert_Equal
           (Project_Tools.Files.Read_Raw_File (To_String (Backup)), "listed", "the sweep put the payload back");

         Text := To_Unbounded_String (Listed (Odd_Folder, Did_Fail => Failed));
         Assert (not Failed and then Printed_Payload (To_String (Text), Original) /= "",
                 "--list-recoveries FOLDER shows that folder's payload");
         Files_Suite.Support.Assert_Equal
           (Files.Recovery_CLI.Testing.Unescaped (Printed_Payload (To_String (Text), Original)),
            Files.IO.Fs_Primitives.Full_Name (To_String (Backup)),
            "the printed payload path reads back as the payload");
         Files_Suite.Support.Assert_Equal
           (Listed (Other, Did_Fail => Failed), "", "a folder holding no payload lists nothing");
         Assert (not Failed, "an empty folder's list does not fail");

         Files_Suite.Support.Assert_Equal (Listed (Original, Did_Fail => Failed), "", "a file is not listed");
         Assert (Failed, "--list-recoveries refuses a path that is no folder");
         Files_Suite.Support.Assert_Equal
           (Listed (Odd_Folder, Other, Did_Fail => Failed), "", "two folders list nothing");
         Assert (Failed, "--list-recoveries takes at most one folder");
         if Files_Suite.Support.Disk.Create_Symlink (Odd_Folder, Join (Root, "linked folder")) then
            Files_Suite.Support.Assert_Equal
              (Listed (Join (Root, "linked folder"), Did_Fail => Failed), "", "a link to a folder is not listed");
            Assert (Failed, "--list-recoveries refuses a link to a folder");
         else
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Recovery_Command_Line");
         end if;

         --  What the list printed is what --recover reads.
         Assert (Run ("--recover", Printed_Payload (To_String (Text), Original)) and then not Failed,
                 "--recover takes the payload path as the list printed it");
         Files_Suite.Support.Assert_Equal
           (Project_Tools.Files.Read_Raw_File (Original), "listed", "and puts the original back");
      end;

      --  The list keeps each path on its line and in its field, and sends no
      --  control byte to the terminal; a path pasted from it reads back.
      declare
         Odd : constant String := "/x/a" & ASCII.HT & "b" & ASCII.LF & "c" & ASCII.ESC & "[2J" & ASCII.CR;
         Odd_Windows : constant String := "C:\x\a" & ASCII.HT & "b" & ASCII.ESC;
      begin
         if Hostkit.Fs.Separator = '\' then
            Files_Suite.Support.Assert_Equal
              (Files.Recovery_CLI.Testing.Escaped (Odd_Windows), "C:\x\a\tb\x1b",
               "control bytes print escaped, separators as they are");
            Files_Suite.Support.Assert_Equal
              (Files.Recovery_CLI.Testing.Unescaped ("C:\temp\x41"), "C:\temp\x41", "a Windows path reads as it is");
         else
            Files_Suite.Support.Assert_Equal
              (Files.Recovery_CLI.Testing.Escaped (Odd & "\"), "/x/a\tb\nc\x1b[2J\r\\",
               "control bytes and backslashes print escaped");
            Files_Suite.Support.Assert_Equal
              (Files.Recovery_CLI.Testing.Unescaped (Files.Recovery_CLI.Testing.Escaped (Odd & "\q")), Odd & "\q",
               "a printed path reads back as the path");
         end if;
         Files_Suite.Support.Assert_Equal
           (Files.Recovery_CLI.Testing.Escaped ("/plain/" & "caf" & Character'Val (16#C3#) & Character'Val (16#A9#)),
            "/plain/" & "caf" & Character'Val (16#C3#) & Character'Val (16#A9#),
            "a path with nothing to escape prints as it is");
      end;
   end Test_Recovery_Command_Line;

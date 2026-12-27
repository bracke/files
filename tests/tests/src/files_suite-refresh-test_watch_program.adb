with GNAT.OS_Lib;
with Files.IO.Exclusive_Streams;
with Files.Jobs.Folder_Watch;
with Files.Jobs.Helper_Modes.Testing;
with Files.Jobs.Process;
with Files.Protocol_Names;
with Files_Suite.Support.Timing;
with Hostkit.Fs;
with Hostkit.Spawn.Supervision;
separate (Files_Suite.Refresh)
   --  The folder watch's own program (files-watch): a window starts it for a
   --  watch and for nothing else, when it lies beside the running files and
   --  is of the same installation; and it does the helper's work, from the
   --  request to the cancel.
   procedure Test_Watch_Program (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package HM renames Files.Jobs.Helper_Modes;
      function Companion (Flag, Own, Program : String) return String
        renames Files.Jobs.Helper_Modes.Testing.Companion_Program;

      Name    : constant String := "files-watch" & Hostkit.Fs.Executable_Suffix;
      Bin     : constant String := Join (Root, "bin");
      Beside  : constant String := Join (Bin, Name);
      Fake    : constant String := Join (Bin, "files");
      --  The suite runs from tests/: the program the app's build made.
      Built   : constant String := Hostkit.Fs.Join
        (Hostkit.Fs.Join (Hostkit.Fs.Join (Ada.Directories.Current_Directory, ".."), "bin"), Name);
      Folder  : constant String := Join (Root, "watched");
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Bin);
      Assert (Companion (HM.Flag (HM.Watch), Fake, Fake) = "", "without its own program, files is the watch's helper");
      --  Asked only whether it is a program, never started. (Windows goes by the
      --  name's ending and refuses a copy of the suite's own running program.)
      Write_Binary_File (Beside, "stand-in");
      GNAT.OS_Lib.Set_Executable (Beside);
      Assert (Companion (HM.Flag (HM.Watch), Fake, Fake) = Beside, "the watch's own program beside files is started");
      Assert (Companion (HM.Flag (HM.Refresh), Fake, Fake) = "", "every other helper is files itself");
      Assert (Companion (HM.Flag (HM.Watch), Fake, "/proc/self/exe") = "",
              "files replaced since it started: the program beside it is another version's");
      Assert (Companion (HM.Flag (HM.Watch), "", "") = "", "a host that will not name this program: files itself");

      if not Ada.Directories.Exists (Built) then
         Files_Suite.Support.Skip ("Test_Watch_Program", "files is not built, so neither is " & Name);
         return;
      end if;
      Ada.Directories.Create_Path (Folder);
      declare
         Job       : Files.Jobs.Process.Session;
         File      : aliased Files.IO.Exclusive_Streams.Output_Stream;
         Arguments : Files.Types.String_Vectors.Vector;
         Child     : Hostkit.Spawn.Process_Handle;
         Status    : Hostkit.Spawn.Status;
         Seen      : Boolean := False;

         procedure Await_File (Name : String) is
         begin
            Seen := False;
            for Attempt in Files_Suite.Support.Timing.Polling loop
               Seen := Ada.Directories.Exists (Files.Jobs.Process.Path (Job, Name));
               exit when Seen;
            end loop;
         end Await_File;
      begin
         Files.Jobs.Process.Reserve (Job);
         Files.IO.Exclusive_Streams.Create (File, Files.Jobs.Process.Path (Job, Files.Jobs.Process.Request_File));
         Files.Jobs.Folder_Watch.Write_Request (File'Access, Folder);
         Files.IO.Exclusive_Streams.Close (File);
         Arguments.Append (To_Unbounded_String (HM.Flag (HM.Watch)));
         Arguments.Append (To_Unbounded_String (Files.Jobs.Process.Path (Job, "")));
         Assert (HM.Start_Helper (Arguments, Child, Program => Built), Name & " starts");
         Await_File (Files.Protocol_Names.Native_Watch_File);
         Assert (Seen, Name & " says it reports changes");
         Write_Binary_File (Join (Folder, "new.txt"), "new");
         Await_File (Files.Protocol_Names.Changed_File);
         Files.Jobs.Process.Cancel (Job);
         Assert (Seen, Name & " posts a change of its folder");
         Seen := False;
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Seen := Hostkit.Spawn.Supervision.Has_Ended (Child, Status);
            exit when Seen;
         end loop;
         Assert (Seen, Name & " ends once cancelled");
         Hostkit.Spawn.Release (Child);
         Files.Jobs.Process.Reset (Job);
      end;
   end Test_Watch_Program;

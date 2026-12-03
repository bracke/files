with Ada.Environment_Variables;
with Files.Operations.Navigation;
with Files_Suite.Support.Guards;
separate (Files_Suite.Names)
   procedure Test_Expand_User_Path (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  A home of the test's own: "~" stands for the home it is handed, not
      --  for one the host is asked again.
      Home : constant String := Join (Root, "tilde-home");

      function E (S : String) return String is (Files.File_System.Expand_User_Path (S, Home));

      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Files_Suite.Support.Guards.Save (Environment, "HOME");
      Files_Suite.Support.Guards.Save (Environment, "USERPROFILE");
      Reset_Root;
      Ada.Directories.Create_Path (Home);
      Files_Suite.Support.Assert_Equal (E ("~"), Home, "a bare tilde expands to the home directory");
      Files_Suite.Support.Assert_Equal (E ("~/Downloads"), Home & "/Downloads", "a leading ~/ expands to home");
      if Hostkit.Host.Current = Hostkit.Host.Windows then
         Files_Suite.Support.Assert_Equal
           (E ("~\Downloads"),
            Home & "\Downloads",
            "a leading Windows tilde path expands to the host profile");
      else
         Files_Suite.Support.Assert_Equal
           (E ("~\Downloads"),
            "~\Downloads",
            "a POSIX backslash after tilde remains part of the path");
      end if;
      Files_Suite.Support.Assert_Equal (E ("/absolute/dir"), "/absolute/dir", "an absolute path is left unchanged");
      Files_Suite.Support.Assert_Equal
        (E ("relative/dir"),
         "relative/dir",
         "a relative path without a tilde is unchanged");
      Files_Suite.Support.Assert_Equal
        (E ("/data/~"),
         "/data/~",
         "a tilde that is not the first component is left alone");
      Files_Suite.Support.Assert_Equal (E ("~user/x"), "~user/x", "a ~user other-home reference is not expanded");
      Files_Suite.Support.Assert_Equal (E (""), "", "empty stays empty");
      Files_Suite.Support.Assert_Equal
        (Files.File_System.Expand_User_Path ("~", ""), "~", "with no home a tilde stays as typed");

      --  In the window: "~" typed in the path field goes where the Home
      --  button does (the window's home), even when the host's profile
      --  variable names a folder that is gone.
      declare
         Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Model    : Files.Model.Window_Model;
         Result   : Files.Operation_Results.Operation_Result;
      begin
         Ada.Environment_Variables.Set ("HOME", Join (Root, "stale-home"));
         Ada.Environment_Variables.Set ("USERPROFILE", Join (Root, "stale-home"));
         Files.Model.Initialize (Model, Root, Files.Items.Item_Vectors.Empty_Vector, Home);
         Files.Model.Set_Path_Input_Text (Model, "~");
         Result := Files.Operations.Navigation.Commit_Path_Input (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Result.Status, Files.Operation_Results.Operation_Navigated, "a typed tilde is opened");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Current_Path (Model), Ada.Directories.Full_Name (Home),
            "the typed tilde opens the window's home, as the Home button does");
      end;
   end Test_Expand_User_Path;

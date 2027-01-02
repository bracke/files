with Hostkit.Metadata;
with Files.Controller.Testing;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Files.Prompts;
with Files_Suite.Support.Models;
with Guikit.Input;
separate (Files_Suite.Operations)
   --  The permissions typed reach everything in the selected folder: a
   --  folder stays one that is entered, a program one that runs, a link's
   --  target is left alone; one Undo brings all of it back.
   procedure Test_Tree_Permissions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "tree-mode");
      Outside  : constant String := Join (Root, "outside.txt");
      Model    : Files.Model.Window_Model;

      procedure Expect (Path : String; Bits : Natural; What : String) is
         Available : Boolean;
         Found     : constant Natural := Files.File_System.Permissions.Permission_Bits_Of (Path, Available);
      begin
         Assert (Available, What & " can be read");
         Files_Suite.Support.Assert_Equal (Found mod 8#1000#, Bits, What);
      end Expect;

      procedure Allow (Path : String; Bits : Natural) is
      begin
         Assert (Hostkit.Metadata.Set_Permissions (Path, Bits), "a permission is set up");
      end Allow;

      procedure Finish (Started : Files.Operation_Results.Operation_Result; What : String) is
      begin
         Assert (Complete_Operation (Model, Settings, Started).Status = Files.Operation_Results.Operation_Success,
                 What);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", What & " with nothing to say");
      end Finish;
   begin
      Files_Suite.Support.Assert_Equal (Files.Prompts.Mode_In_Tree (8#640#, 8#600#, Folder => True), 8#750#, "folder");
      Files_Suite.Support.Assert_Equal (Files.Prompts.Mode_In_Tree (8#640#, 8#600#, Folder => False), 8#640#, "file");
      Files_Suite.Support.Assert_Equal
        (Files.Prompts.Mode_In_Tree (8#644#, 8#4700#, Folder => False), 8#4755#, "a program, its special bits kept");
      if not Files.File_System.Permissions.Supports_Permissions then
         return;
      end if;
      Reset_Root;
      Ada.Directories.Create_Path (Join (Dir, "top/inner"));
      Write_Binary_File (Join (Dir, "top/inner/a.txt"), "a");
      Write_Binary_File (Join (Dir, "top/run.exe"), "r");
      Write_Binary_File (Outside, "o");
      Allow (Join (Dir, "top/inner/a.txt"), 8#600#);
      Allow (Join (Dir, "top/run.exe"), 8#700#);
      Allow (Join (Dir, "top/inner"), 8#700#);
      Allow (Join (Dir, "top"), 8#700#);
      Allow (Outside, 8#600#);
      if not Hostkit.Fs.Create_Link (Outside, Join (Dir, "top/link")) then
         Files_Suite.Support.Disk.Link_Not_Made ("Test_Tree_Permissions");
         return;
      end if;
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Select_Name (Model, "top");
      Files_Suite.Support.Models.Run_Command (Files.Commands.Set_Tree_Permissions_Command, Model);
      Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Tree_Permissions, "it asks");
      Files.Model.Command_Palette.Set_Query (Model, "644");
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Finish (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation, "changed");
      Expect (Join (Dir, "top"), 8#755#, "the folder");
      Expect (Join (Dir, "top/inner"), 8#755#, "the folder in it");
      Expect (Join (Dir, "top/inner/a.txt"), 8#644#, "the file in that");
      Expect (Join (Dir, "top/run.exe"), 8#755#, "the program");
      Expect (Outside, 8#600#, "what a link names is left alone");
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Name (Model), "top", "it stays selected");
      Finish (Files_Suite.Operation_Commands.Undo_Last (Model, Settings), "undone");
      Expect (Join (Dir, "top/inner/a.txt"), 8#600#, "the file's are back");
      Expect (Join (Dir, "top"), 8#700#, "and the folder's");
   end Test_Tree_Permissions;

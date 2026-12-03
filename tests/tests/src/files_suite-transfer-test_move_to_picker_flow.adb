with Files_Suite.Support.Models;
with Files.Model.Jobs;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.Model.Tree_Panel;
separate (Files_Suite.Transfer)
   procedure Test_Move_To_Picker_Flow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Src_Dir  : constant String := Join (Root, "moveto-src");
      Dest_Dir : constant String := Join (Root, "moveto-dest");
      A_Src    : constant String := Join (Src_Dir, "a.txt");
      A_Dest   : constant String := Join (Dest_Dir, "a.txt");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Routed   : Files.Controller.Controller_Result;
      Undone   : Files.Operation_Results.Operation_Result;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (A_Src, "AAA");

      Load := Files_Suite.Listings.Load_Directory (Src_Dir, Settings);
      Files.Model.Initialize (Model, Src_Dir, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "a.txt");

      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Move_To_Command, Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "move-to command starts the picker");
      Assert
        (Files.Model.Tree_Panel.Pick_Mode_Of (Model) = Files.Model.Pick_Move,
         "the picker records move intent");

      Files.Model.Tree_Panel.Set_Pick_Target (Model, Dest_Dir);
      Confirm_Pick (Model, Settings);
      --  The move runs in a helper, as in the window: drive it to its end.
      Files_Suite.Support.Discard (Files_Suite.Support.Models.Finish_Paste (Model, Settings));

      Assert (Ada.Directories.Exists (A_Dest), "a.txt is moved to the destination");
      Assert (not Ada.Directories.Exists (A_Src), "a.txt is removed from the source");

      Undone := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal (Undone.Status, Files.Operation_Results.Operation_Success,
                                        "the move is undoable");
      Assert (Ada.Directories.Exists (A_Src), "undo returns a.txt to the source");
      Assert (not Ada.Directories.Exists (A_Dest), "undo removes a.txt from the destination");
   end Test_Move_To_Picker_Flow;

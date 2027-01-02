with Files.Commands.Status;
with Files.Model.Handover;
with Files.UI_Types;
with Files_Suite.Support.Models;
separate (Files_Suite.Operations)
   --  Files are offered to the desktop as far as the host takes them and the
   --  selection is fit for it; what is asked for is handed out as it was
   --  selected, and only a failure is said.
   procedure Test_Hand_Files_To_The_Desktop (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.UI_Types.Handover_Kind;
      package Handover renames Files.Model.Handover;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "handed");
      Model    : Files.Model.Window_Model;

      function Enabled (Id : Files.Commands.Command_Id) return Boolean is
        (Files.Commands.Status.Is_Enabled (Id, Model));
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Dir, "folder"));
      Write_Binary_File (Join (Dir, "picture.png"), "a picture by its name");
      Write_Binary_File (Join (Dir, "text.txt"), "text");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);

      Select_Name (Model, "picture.png");
      Handover.Set_Host_Offers (Model, (others => False));
      Assert (not Enabled (Files.Commands.Set_As_Background_Command)
              and then not Enabled (Files.Commands.Send_By_Mail_Command)
              and then not Enabled (Files.Commands.Send_By_Bluetooth_Command),
              "a host that takes nothing is offered nothing");
      Handover.Set_Host_Offers (Model, (others => True));
      Assert (Enabled (Files.Commands.Set_As_Background_Command), "a picture can be the background");
      Assert (Enabled (Files.Commands.Show_On_Map_Command), "its place may be known until its details are read");
      Select_Name (Model, "text.txt");
      Assert (not Enabled (Files.Commands.Set_As_Background_Command), "a text cannot");
      Assert (not Enabled (Files.Commands.Show_On_Map_Command), "a text has no place");
      Assert (Enabled (Files.Commands.Send_By_Mail_Command)
              and then Enabled (Files.Commands.Send_By_Bluetooth_Command),
              "but be sent");
      Select_Name (Model, "folder");
      Assert (not Enabled (Files.Commands.Send_By_Mail_Command), "a folder cannot");

      Select_Name (Model, "picture.png");
      declare
         Before : constant Natural := Handover.Serial (Model);
      begin
         Files_Suite.Support.Models.Run_Command (Files.Commands.Set_As_Background_Command, Model);
         Assert (Handover.Is_Wanted (Model) and then Handover.Wanted (Model) = Files.UI_Types.Set_As_Background
                 and then Handover.Serial (Model) /= Before,
                 "it is asked for, as a request of its own");
      end;
      Select_Name (Model, "text.txt");
      Files_Suite.Support.Assert_Equal
        (To_String (Handover.Wanted_Paths (Model).First_Element), Join (Dir, "picture.png"),
         "for what was selected then");
      Handover.Set_Outcome (Model, Done => True);
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "done, nothing is said");
      Assert (not Handover.Is_Wanted (Model), "and nothing waits");

      Files_Suite.Support.Models.Run_Command (Files.Commands.Send_By_Mail_Command, Model);
      Handover.Set_Outcome (Model, Done => False);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.send_mail.failed", "a failure is said");
      Select_Name (Model, "picture.png");
      Files_Suite.Support.Models.Run_Command (Files.Commands.Show_On_Map_Command, Model);
      Assert (Handover.Wanted (Model) = Files.UI_Types.Show_On_Map, "the map is asked for");
      Handover.Set_Outcome (Model, Done => False);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.show_on_map.failed", "a photo without a place says so");
   end Test_Hand_Files_To_The_Desktop;

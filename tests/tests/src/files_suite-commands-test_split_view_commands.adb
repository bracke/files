with Ada.Directories;
with Files_Suite.Listings;
with Files_Suite.Operations_Support;
with Files.Commands.Context_Menus;
with Files.Commands.Status;
with Files.Model.Jobs;
with Files.Model.Tabs;
with Files.Operation_Results;
separate (Files_Suite.Commands)
   procedure Test_Split_View_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Commands.Command_Id;
      use type Files.Model.Tabs.Request_Kind;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Other    : constant String := Join (Root, "other");

      function Enabled (Id : Files.Commands.Command_Id) return Boolean is
        (Files.Commands.Status.Is_Enabled (Id, Model));

      function Offered (Split : Boolean) return Boolean is
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Files.UI_Types.Context_Menu_Item, Listed_Elsewhere => False, Split => Split);
      begin
         return (for some Index in 1 .. Rows.Count =>
                   Rows.Rows (Index).Command = Files.Commands.Copy_To_Other_Pane_Command);
      end Offered;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Other);
      Write_File (Join (Root, "file.txt"));
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Selection.Select_Matching (Model, "file.txt");

      Assert (Enabled (Files.Commands.Toggle_Split_View_Command), "a window can always be split");
      Assert (not Enabled (Files.Commands.Switch_Pane_Command)
              and then not Enabled (Files.Commands.Copy_To_Other_Pane_Command),
              "one pane has no other to switch or copy to");
      Assert (not Offered (False) and then Offered (True), "an item's menu offers it only when split");

      declare
         Ignored : constant Files.Controller.Controller_Result :=
           Files.Controller.Execute_Non_Settings_Command (Files.Commands.Toggle_Split_View_Command, Model, Settings);
      begin
         Assert (Files.Controller.Take_Tab_Request (Model).Kind = Files.Model.Tabs.Toggle_Split,
                 "Split View asks the window layer for the second pane");
      end;

      Files.Model.Tabs.Set_Other_Pane (Model, True, Other);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Assert (Enabled (Files.Commands.Switch_Pane_Command)
              and then Enabled (Files.Commands.Copy_To_Other_Pane_Command)
              and then Enabled (Files.Commands.Move_To_Other_Pane_Command),
              "split, a file can go to the other pane");
      declare
         Started : constant Files.Controller.Controller_Result :=
           Files.Controller.Execute_Non_Settings_Command (Files.Commands.Copy_To_Other_Pane_Command, Model, Settings);
         Done    : constant Files.Operation_Results.Operation_Result :=
           Files_Suite.Operations_Support.Complete_Operation (Model, Settings, Started.Operation);
      begin
         Assert (Done.Status = Files.Operation_Results.Operation_Success, "the copy succeeds");
         Assert (Ada.Directories.Exists (Join (Other, "file.txt"))
                 and then Ada.Directories.Exists (Join (Root, "file.txt")),
                 "the file is copied into the other pane's folder");
      end;

      Files.Model.Tabs.Set_Other_Pane (Model, True, Root);
      Assert (not Enabled (Files.Commands.Copy_To_Other_Pane_Command),
              "not when the other pane shows the same folder");
   end Test_Split_View_Commands;

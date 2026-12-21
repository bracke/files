with Ada.Directories;
with Files_Suite.Listings;
with Files.Commands.Context_Menus;
with Files.Commands.Status;
separate (Files_Suite.Commands)
   procedure Test_Open_As_Administrator_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Commands.Command_Id;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;

      function Offered (Target : Files.UI_Types.Context_Menu_Target; One_Folder, Elevation : Boolean)
                        return Boolean is
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Target, Listed_Elsewhere => False, One_Folder => One_Folder, Elevation => Elevation);
      begin
         return (for some Index in 1 .. Rows.Count =>
                   Rows.Rows (Index).Command = Files.Commands.Open_As_Administrator_Command);
      end Offered;

      function Enabled return Boolean is
        (Files.Commands.Status.Is_Enabled (Files.Commands.Open_As_Administrator_Command, Model));
   begin
      Assert (not Offered (Files.UI_Types.Context_Menu_Item, True, False)
              and then not Offered (Files.UI_Types.Context_Menu_Empty, False, False),
              "where the host cannot ask, no menu has it");
      Assert (Offered (Files.UI_Types.Context_Menu_Item, True, True), "a folder's menu has it");
      Assert (not Offered (Files.UI_Types.Context_Menu_Item, False, True), "a file's has not");
      Assert (Offered (Files.UI_Types.Context_Menu_Empty, False, True), "and the empty space's, for the folder shown");

      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "sub"));
      Write_File (Join (Root, "file.txt"));
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Assert (not Enabled, "a window that has not asked the host does not offer it");
      Files.Model.Set_Can_Elevate (Model, True);
      Assert (Enabled, "nothing selected, it opens the folder shown");
      Files.Model.Selection.Select_Matching (Model, "sub");
      Assert (Enabled, "one folder selected, it opens that");
      Files.Model.Selection.Select_Matching (Model, "file.txt");
      Assert (not Enabled, "a file is not a folder");
   end Test_Open_As_Administrator_Offered;

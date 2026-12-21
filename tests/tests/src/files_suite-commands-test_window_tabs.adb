with Files.Commands.Context_Menus;
with Files.Commands.Status;
with Files.Item_Lists;
with Files.Model.Tabs;
with Files.Rendering;
with Files.Rendering.Layouts;
separate (Files_Suite.Commands)
   procedure Test_Window_Tabs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Commands.Command_Id;
      use type Files.Model.Tabs.Request_Kind;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Items    : Files.Items.Item_Vectors.Vector;
      Model    : Files.Model.Window_Model;
      Routed   : Files.Controller.Controller_Result;
      Asked    : Files.Model.Tabs.Request;

      function Offers (One_Folder : Boolean; Command : Files.Commands.Command_Id) return Boolean is
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Files.UI_Types.Context_Menu_Item, Listed_Elsewhere => False, One_Folder => One_Folder);
      begin
         return (for some Row in 1 .. Rows.Count => Rows.Rows (Row).Command = Command);
      end Offers;
   begin
      Items.Append (Files.Item_Lists.Make_Item (Root, "folder", Files.Types.Directory_Item, "inode/directory"));
      Items.Append (Files.Item_Lists.Make_Item (Root, "notes.txt", Files.Types.Regular_File_Item, "text/plain"));
      Files.Model.Initialize (Model, Root, Items, Root);

      --  A new window and a new tab show this folder; nothing is asked
      --  before a command asks, and a request is taken once.
      Assert (Files.Model.Tabs.Take_Request (Model).Kind = Files.Model.Tabs.No_Request, "nothing asked at first");
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.New_Tab_Command, Model, Settings);
      Asked := Files.Model.Tabs.Take_Request (Model);
      Assert (Asked.Kind = Files.Model.Tabs.New_Tab and then To_String (Asked.Path) = Root,
              "a new tab shows this folder");
      Assert (Files.Model.Tabs.Take_Request (Model).Kind = Files.Model.Tabs.No_Request, "and is taken once");
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.New_Window_Command, Model, Settings);
      Assert (Files.Model.Tabs.Take_Request (Model).Kind = Files.Model.Tabs.New_Window, "so does a new window");
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Close_Tab_Command, Model, Settings);
      Assert (Files.Model.Tabs.Take_Request (Model).Kind = Files.Model.Tabs.Close_Tab, "a tab is closed");

      --  A selected folder opens in a new tab or window; a file does not.
      Select_Name (Model, "notes.txt");
      Assert (not Files.Model.Selection.One_Folder_Selected (Model)
              and then not Files.Commands.Status.Is_Enabled (Files.Commands.Open_In_New_Tab_Command, Model),
              "a file is not opened in a tab");
      Select_Name (Model, "folder");
      Assert (Files.Model.Selection.One_Folder_Selected (Model)
              and then Files.Commands.Status.Is_Enabled (Files.Commands.Open_In_New_Window_Command, Model),
              "a folder is");
      Routed :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Open_In_New_Window_Command, Model, Settings);
      Asked := Files.Model.Tabs.Take_Request (Model);
      Assert (Asked.Kind = Files.Model.Tabs.New_Window and then To_String (Asked.Path) = Join (Root, "folder"),
              "in a new window showing it");
      Assert (Offers (True, Files.Commands.Open_In_New_Tab_Command)
              and then Offers (True, Files.Commands.Open_In_New_Window_Command)
              and then not Offers (False, Files.Commands.Open_In_New_Tab_Command),
              "the item menu offers them for one folder and not otherwise");

      --  The tabs the window shows: none with one, so no bar; moving
      --  between tabs only with more than one.
      Assert (Files.Model.Tabs.Count (Model) = 1
              and then not Files.Commands.Status.Is_Enabled (Files.Commands.Next_Tab_Command, Model),
              "one tab: nothing to move to");
      declare
         Names : Files.Types.String_Vectors.Vector;
      begin
         Names.Append (To_Unbounded_String ("home"));
         Names.Append (To_Unbounded_String ("src"));
         Files.Model.Tabs.Set_Tabs (Model, Names, 2);
      end;
      Assert (Files.Model.Tabs.Count (Model) = 2 and then Files.Model.Active_Tab (Model) = 2
              and then Files.Commands.Status.Is_Enabled (Files.Commands.Previous_Tab_Command, Model),
              "two tabs: the second shown, the first reachable");
      Assert (Files.Model.Tabs.Name_For ("/home/someone/src/") = "src" and then Files.Model.Tabs.Name_For ("/") = "/"
              and then Files.Model.Tabs.Name_For ("C:\Users") = "Users", "a tab is named by its folder");

      --  The bar: under the toolbar while there are tabs, the view below it.
      declare
         Snapshot : Files.Rendering.View_Snapshot;
         Plain    : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, 1000, 600, 20);
         Close    : Boolean;
      begin
         Snapshot.Tab_Names := Files.Model.Tab_Names (Model);
         Snapshot.Active_Tab := 2;
         declare
            Tabbed : constant Files.Rendering.Layout_Metrics :=
              Files.Rendering.Layouts.Calculate_Layout (Snapshot, 1000, 600, 20);
            First  : constant Files.Rendering.Layouts.Tab_Place := Files.Rendering.Layouts.Tab_Place_Of (Tabbed, 2, 1);
         begin
            Assert (Files.Rendering.Layouts.Tab_Bar_Rows_Height (Plain) = 0, "one tab has no bar");
            Assert (Files.Rendering.Layouts.Tab_Bar_Rows_Height (Tabbed) > 0
                    and then Tabbed.Main_Y = Plain.Main_Y + Files.Rendering.Layouts.Tab_Bar_Rows_Height (Tabbed)
                    and then Tabbed.Main_Height + Files.Rendering.Layouts.Tab_Bar_Rows_Height (Tabbed)
                      = Plain.Main_Height,
                    "the view starts below the bar");
            Assert (Files.Rendering.Layouts.Tab_At (Tabbed, 2, First.X + 2, Tabbed.Toolbar_Height + 2, Close) = 1
                    and then not Close, "a press on a tab is on it");
            Assert (Files.Rendering.Layouts.Tab_At
                      (Tabbed, 2, First.Close_X + 1, Tabbed.Toolbar_Height + 2, Close) = 1
                    and then Close, "and on its close button");
            Assert (Files.Rendering.Layouts.Tab_At (Tabbed, 2, 999, Tabbed.Toolbar_Height + 2, Close) = 0
                    and then Files.Rendering.Layouts.Tab_At (Tabbed, 2, First.X + 2, Tabbed.Main_Y + 2, Close) = 0,
                    "past the tabs, or below the bar, on none");
         end;
      end;
      pragma Unreferenced (Routed);
   end Test_Window_Tabs;

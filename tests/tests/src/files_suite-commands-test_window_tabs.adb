with Files.Application.Place_History.Testing;
with Files.Application.Window_System.Testing;
with Files.Model.Selection;
with Files.Settings.Path_References;
with Ada.Text_IO;
with Ada.Containers;
with Files.Application.Testing;
with Files.Commands.Context_Menus;
with Files.Commands.Status;
with Files.Item_Lists;
with Files.Model.Tabs;
with Files.Rendering;
with Files.Rendering.Layouts.Tabs;
with Files.Session.Testing;
with Guikit.Layout;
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

      function Tab_Menu_Offers
        (Last_Tab : Boolean; Command : Files.Commands.Command_Id; Only_Tab : Boolean := False) return Boolean is
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Files.UI_Types.Context_Menu_Tab, Listed_Elsewhere => False, Last_Tab => Last_Tab,
              Only_Tab => Only_Tab);
      begin
         return (for some Row in 1 .. Rows.Count => Rows.Rows (Row).Command = Command);
      end Tab_Menu_Offers;

      function Offers (One_Folder : Boolean; Command : Files.Commands.Command_Id) return Boolean is
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Files.UI_Types.Context_Menu_Item, Listed_Elsewhere => False, One_Folder => One_Folder);
      begin
         return (for some Row in 1 .. Rows.Count => Rows.Rows (Row).Command = Command);
      end Offers;

      --  A tab a session keeps, nothing told of it but its folder.
      function Kept_At (Path : String) return Files.Model.Tabs.Kept_Tab is
        (Path => To_Unbounded_String (Path), others => <>);
   begin
      Reset_Root;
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
         Paths : Files.Types.String_Vectors.Vector;
      begin
         Paths.Append (To_Unbounded_String ("/home"));
         Paths.Append (To_Unbounded_String ("/home/src"));
         Files.Model.Tabs.Set_Tabs (Model, Paths, 2);
         Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Reopen_Closed_Tab_Command, Model),
                 "no tab closed, none to open again");
         Files.Model.Tabs.Set_Tabs (Model, Paths, 2, Can_Reopen => True);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Reopen_Closed_Tab_Command, Model),
                 "a closed tab can be opened again");
         Routed :=
           Files.Controller.Execute_Non_Settings_Command (Files.Commands.Reopen_Closed_Tab_Command, Model, Settings);
         Assert (Files.Model.Tabs.Take_Request (Model).Kind = Files.Model.Tabs.Reopen_Tab,
                 "and the window is asked to");
         Assert (Tab_Menu_Offers (True, Files.Commands.Reopen_Closed_Tab_Command)
                 and then Tab_Menu_Offers (False, Files.Commands.Reopen_Closed_Tab_Command),
                 "the tab menu always lists it, disabled as the command is");
      end;
      Assert (To_String (Files.Model.Tab_Names (Model) (2)) = "src"
              and then To_String (Files.Model.Tab_Paths (Model) (2)) = "/home/src",
              "a tab carries its name and its folder");
      Assert (Files.Model.Tabs.Count (Model) = 2 and then Files.Model.Active_Tab (Model) = 2
              and then Files.Commands.Status.Is_Enabled (Files.Commands.Previous_Tab_Command, Model),
              "two tabs: the second shown, the first reachable");
      Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Close_Other_Tabs_Command, Model)
              and then Files.Commands.Status.Is_Enabled (Files.Commands.Move_Tab_To_Window_Command, Model)
              and then not Files.Commands.Status.Is_Enabled (Files.Commands.Close_Tabs_To_Right_Command, Model),
              "the last of two tabs: the others close, none are after it");
      Routed :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Close_Other_Tabs_Command, Model, Settings);
      Assert (Files.Model.Tabs.Take_Request (Model).Kind = Files.Model.Tabs.Close_Other_Tabs, "the others are closed");
      Routed :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Move_Tab_To_Window_Command, Model, Settings);
      Asked := Files.Model.Tabs.Take_Request (Model);
      Assert (Asked.Kind = Files.Model.Tabs.Detach_Tab and then Asked.Tab = 0, "the shown tab gets a window");
      Files.Controller.Ask_For_Tab_Move (Model, 2, 1);
      Asked := Files.Model.Tabs.Take_Request (Model);
      Assert (Asked.Kind = Files.Model.Tabs.Move_Tab and then Asked.Tab = 2 and then Asked.To = 1,
              "a tab dragged along the bar moves");
      Files.Controller.Ask_For_Tab_Menu (Model, 1, 40, 30);
      Asked := Files.Model.Tabs.Take_Request (Model);
      Assert (Asked.Kind = Files.Model.Tabs.Tab_Menu and then Asked.Tab = 1 and then Asked.X = 40 and then Asked.Y = 30,
              "a right press on a tab asks for its menu, where it went down");
      Assert (Tab_Menu_Offers (False, Files.Commands.Close_Tabs_To_Right_Command)
              and then not Tab_Menu_Offers (True, Files.Commands.Close_Tabs_To_Right_Command)
              and then Tab_Menu_Offers (True, Files.Commands.Move_Tab_To_Window_Command)
              and then Tab_Menu_Offers (True, Files.Commands.Close_Other_Tabs_Command),
              "the tab menu offers closing the tabs after it only where there are some");
      Assert (Tab_Menu_Offers (True, Files.Commands.Close_Tab_Command, Only_Tab => True)
              and then not Tab_Menu_Offers (True, Files.Commands.Close_Other_Tabs_Command, Only_Tab => True)
              and then not Tab_Menu_Offers (True, Files.Commands.Move_Tab_To_Window_Command, Only_Tab => True),
              "the only tab has no others to close, and a window of its own");
      Assert (Tab_Menu_Offers (True, Files.Commands.Toggle_Split_View_Command)
              and then Tab_Menu_Offers (True, Files.Commands.Toggle_Split_View_Command, Only_Tab => True),
              "every tab's menu offers Split View");

      --  Where a tab is let go is known under X11 alone.
      --  KDE is told the folders shown, under files.desktop's name.
      Assert (Files.Application.Place_History.Testing.Is_Kde ("KDE")
              and then Files.Application.Place_History.Testing.Is_Kde ("ubuntu:KDE")
              and then not Files.Application.Place_History.Testing.Is_Kde ("GNOME")
              and then not Files.Application.Place_History.Testing.Is_Kde (""),
              "KDE among the desktop's names");
      declare
         Sent    : constant Files.Types.String_Vectors.Vector :=
           Files.Application.Place_History.Testing.Message ("/home/a b, 'c'");
         Dropped : constant Files.Types.String_Vectors.Vector :=
           Files.Application.Place_History.Testing.Forget_Message;
      begin
         Files_Suite.Support.Assert_Equal (To_String (Sent (6)), "string:files", "the program's entry");
         Files_Suite.Support.Assert_Equal (To_String (Sent (8)), "string:/home/a b, 'c'", "the folder as it is");
         --  Only this program's folders are named: the others' stay.
         Files_Suite.Support.Assert_Equal (To_String (Dropped (7)), "string:files", "what is forgotten is files' own");
      end;

      Assert (Files.Application.Window_System.Testing.Asks_For_X11 (":0", "wayland-0", 3, 4)
              and then Files.Application.Window_System.Testing.Asks_For_X11 (":0", "wayland-0", 4, 0)
              and then not Files.Application.Window_System.Testing.Asks_For_X11 (":0", "wayland-0", 3, 3)
              and then not Files.Application.Window_System.Testing.Asks_For_X11 ("", "wayland-0", 3, 4)
              and then not Files.Application.Window_System.Testing.Asks_For_X11 (":0", "", 3, 4),
              "X11 is asked for on a Wayland desktop serving both, of a GLFW that can choose");

      --  What a closed tab is opened again with.
      declare
         Kept   : Files.Model.Tabs.Kept_Tab;
         Again  : Files.Model.Window_Model;
         Folder : constant String := Files.Model.Current_Path (Model);
      begin
         Kept := Files.Model.Tabs.Keep (Model);
         Assert (To_String (Kept.Path) = Folder, "a closed tab keeps its folder");
         Kept.Back.Append (To_Unbounded_String ("/back"));
         Kept.Forward.Append (To_Unbounded_String ("/forward"));
         Kept.Selected.Append (To_Unbounded_String ("/no/such/item"));
         Again := Model;
         Files.Controller.Bring_Back_Tab (Again, Kept);
         Assert (Files.Model.Can_Go_Back (Again) and then Files.Model.Back_Target (Again) = "/back"
                 and then Files.Model.Can_Go_Forward (Again) and then Files.Model.Forward_Target (Again) = "/forward",
                 "Back and Forward go where they did");
         Assert (Files.Model.Selection.Selected_Count (Again) = Files.Model.Selection.Selected_Count (Model),
                 "what was selected is again, but for an item gone since");
      end;
      Assert (Files.Model.Tabs.Name_For ("/home/someone/src/") = "src" and then Files.Model.Tabs.Name_For ("/") = "/"
              and then Files.Model.Tabs.Name_For ("C:\Users") = "Users", "a tab is named by its folder");

      --  The bar: over the toolbar while there are tabs, the view below both.
      declare
         Snapshot : Files.Rendering.View_Snapshot;
         Bare     : constant Files.Rendering.View_Snapshot := Snapshot;
         Plain    : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, 1000, 600, 20);
         use type Files.Rendering.Layouts.Tabs.Tab_Hit;
      begin
         Snapshot.Tab_Names := Files.Model.Tab_Names (Model);
         Snapshot.Active_Tab := 2;
         declare
            Tabbed : constant Files.Rendering.Layout_Metrics :=
              Files.Rendering.Layouts.Calculate_Layout (Snapshot, 1000, 600, 20);
            Strip  : constant Files.Rendering.Layouts.Tabs.Tab_Strip :=
              Files.Rendering.Layouts.Tabs.Strip_Of (Snapshot, Tabbed);
            First  : constant Files.Rendering.Layouts.Tabs.Tab_Place :=
              Files.Rendering.Layouts.Tabs.Place_Of (Strip, 1);

            function Hit (X, Y : Natural) return Files.Rendering.Layouts.Tabs.Tab_Hit is
              (Files.Rendering.Layouts.Tabs.Hit_At (Tabbed, Strip, X, Y));

            Frame : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands (Snapshot, 1000, 600, 20);

            --  The tooltip at (X, 2): the last one there, as a hover takes it.
            function Tip (X : Natural) return String is
            begin
               for C of reverse Frame.Tooltips loop
                  if X in C.X .. C.X + C.Width - 1 and then 2 in C.Y .. C.Y + C.Height - 1 then
                     return To_String (C.Text);
                  end if;
               end loop;
               return "";
            end Tip;
         begin
            Files_Suite.Support.Assert_Equal
              (Tip (First.X + 2), To_String (Snapshot.Tab_Names (1)), "a tab's tooltip says where it is");
            Files_Suite.Support.Assert_Equal
              (Tip (First.Close_X + 1), Files.Localization.Text ("command.tab.close"),
               "its close button's says what it does");
            Files_Suite.Support.Assert_Equal
              (First.X + First.Width - 1 - (First.Close_X + First.Close_Width),
               (Files.Rendering.Layouts.Tab_Bar_Rows_Height (Snapshot, 20) - First.Close_Width) / 2,
               "which stands as far from the tab's right line as from its top");
            Assert (Files.Rendering.Layouts.Tab_Bar_Rows_Height (Bare, 20) = 0, "one tab has no bar");
            Assert (Files.Rendering.Layouts.Tab_Bar_Rows_Height (Snapshot, 20) > 0
                    and then Tabbed.Main_Y = Plain.Main_Y + Files.Rendering.Layouts.Tab_Bar_Rows_Height (Snapshot, 20)
                    and then Tabbed.Main_Height + Files.Rendering.Layouts.Tab_Bar_Rows_Height (Snapshot, 20)
                      = Plain.Main_Height,
                    "the view starts below the bar");
            Assert (Files.Rendering.Layouts.Toolbar_Y (Bare, 20) = 0
                    and then Files.Rendering.Layouts.Toolbar_Y (Snapshot, 20)
                      = Files.Rendering.Layouts.Tab_Bar_Rows_Height (Snapshot, 20)
                    and then Files.Rendering.Layouts.Toolbar_Y (Snapshot, 20) + Tabbed.Toolbar_Height = Tabbed.Main_Y,
                    "the tabs come first, then the toolbar, then the view");
            Assert (Hit (First.X + 2, 2) = (Files.Rendering.Layouts.Tabs.Tab_Part_Name, 1),
                    "a press on a tab is on it");
            Assert (Hit (First.Close_X + 1, 2) = (Files.Rendering.Layouts.Tabs.Tab_Part_Close, 1),
                    "and on its close button");
            Assert (Hit (Strip.New_X + 1, 2) = (Files.Rendering.Layouts.Tabs.New_Button, 0),
                    "after the last tab is the New Tab button");
            Assert (Hit (999, 2) = (Files.Rendering.Layouts.Tabs.No_Part, 0)
                    and then Hit (First.X + 2, Files.Rendering.Layouts.Toolbar_Y (Snapshot, 20) + 2)
                      = (Files.Rendering.Layouts.Tabs.No_Part, 0),
                    "past it, or below the bar, nothing");
         end;
      end;
      --  A tab is seven lines wide, one whose name needs more as wide as the
      --  name; in a bar too narrow the widest gives way, not the others.
      declare
         package Bar renames Files.Rendering.Layouts.Tabs;
         Long  : constant String := "a folder with quite a long name";
         Names : Files.Types.String_Vectors.Vector;

         function Width_Of (Room : Positive; Tab : Positive) return Natural is
           (Bar.Place_Of (Bar.Strip_Of (Room, 20, Names, 1), Tab).Width);
      begin
         Names.Append (To_Unbounded_String ("src"));
         Names.Append (To_Unbounded_String (Long));
         Names.Append (To_Unbounded_String ("docs"));
         Files_Suite.Support.Assert_Equal (Width_Of (2_000, 1), 140, "a short name's tab has the usual width");
         Assert (Width_Of (2_000, 2) > 140, "a long name's is wider");
         Files_Suite.Support.Assert_Equal
           (Bar.Place_Of (Bar.Strip_Of (2_000, 20, Names, 1), 2).Name_Width,
            Guikit.Layout.Label_Pixel_Width (Long, Guikit.Layout.Caret_Advance_Width (20)),
            "just so that all of it shows");
         Files_Suite.Support.Assert_Equal
           (Bar.Place_Of (Bar.Strip_Of (2_000, 20, Names, 1), 3).X, 140 + Width_Of (2_000, 2),
            "the next begins where it ends");
         Assert (Width_Of (500, 1) = 140 and then Width_Of (500, 3) = 140
                 and then Width_Of (500, 2) in 141 .. Width_Of (2_000, 2) - 1,
                 "short of room, the widest gives way alone");
      end;

      --  Tabs too many to read are scrolled: every width and count puts the
      --  shown tabs, at a readable width, and the buttons side by side inside
      --  the bar, and each tab can be brought into view.
      for Tabs_Open in 2 .. 60 loop
         for Step in 1 .. 12 loop
            declare
               package Bar renames Files.Rendering.Layouts.Tabs;
               Width : constant Positive := Step * 200;
               Names : constant Files.Types.String_Vectors.Vector :=
                 Files.Types.String_Vectors.To_Vector
                   (To_Unbounded_String ("a folder of some length"), Ada.Containers.Count_Type (Tabs_Open));
               Start : constant Bar.Tab_Strip := Bar.Strip_Of (Width, 20, Names, 1);
               Far   : constant Bar.Tab_Strip := Bar.Strip_Of (Width, 20, Names, 1_000);
            begin
               Assert (Start.New_X + Start.Button_W <= Width and then Start.Shown in 1 .. Tabs_Open,
                       "the bar holds its tabs and buttons");
               Assert (Start.Scrolls = (Start.Shown < Tabs_Open), "it scrolls when tabs are left out");
               Assert (Width < 400 or else Bar.Place_Of (Start, 1).Width >= 120, "a tab stays wide enough to read");
               Assert (Far.First + Far.Shown - 1 = Tabs_Open, "scrolled to its end the last tab closes the bar");
               for Tab in 1 .. Tabs_Open loop
                  Assert
                    (Bar.Place_Of
                       (Bar.Strip_Of (Width, 20, Names, Bar.First_Showing (Start, Tab)), Tab).Width > 0
                     and then Bar.Place_Of
                       (Bar.Strip_Of (Width, 20, Names, Bar.First_Showing (Far, Tab)), Tab).Width > 0,
                     "any tab can be brought into view");
               end loop;
            end;
         end loop;
      end loop;

      --  The session: kept beside the settings, every window with its tabs,
      --  only folders still there opened again, the shown one with them,
      --  and taken once.
      declare
         use type Ada.Containers.Count_Type;
         Settings_File : constant String := Join (Root, "settings.conf");
         Kept          : Files.Session.Window_Vectors.Vector;
         Window        : Files.Session.Saved_Tabs;
         Read          : Files.Session.Window_Vectors.Vector;
      begin
         Assert (Files.Session.Take (Settings_File).Is_Empty, "no session, no windows");
         Assert (Files.Session.Testing.Path_For (Settings_File) = Join (Root, "session.conf")
                 and then Files.Session.Testing.Path_For ("") = "", "kept beside the settings");
         Ada.Directories.Create_Path (Join (Root, "one"));
         Ada.Directories.Create_Path (Join (Root, "two"));
         Ada.Directories.Create_Path (Join (Root, "three"));
         --  The icon's places: the recent folders, a file as its folder,
         --  without repeats or what is gone, freshest first, at most Count.
         declare
            Recent : Files.Settings.Settings_Model;
            File   : Ada.Text_IO.File_Type;
            Places : Files.Types.String_Vectors.Vector;
         begin
            Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Join (Join (Root, "one"), "note.txt"));
            Ada.Text_IO.Close (File);
            Files.Settings.Path_References.Note_Recent (Recent, Join (Root, "three"));
            Files.Settings.Path_References.Note_Recent (Recent, Join (Root, "one"));
            Files.Settings.Path_References.Note_Recent (Recent, Join (Root, "gone"));
            Files.Settings.Path_References.Note_Recent (Recent, Join (Join (Root, "one"), "note.txt"));
            Files.Settings.Path_References.Note_Recent (Recent, Join (Root, "two"));
            Places := Files.Settings.Path_References.Recent_Folders (Recent, 10);
            Assert (Places.Length = 3 and then To_String (Places (1)) = Join (Root, "two")
                    and then To_String (Places (2)) = Join (Root, "one")
                    and then To_String (Places (3)) = Join (Root, "three"),
                    "the icon offers the recent folders, a file as its folder, once each");
            Assert (Files.Settings.Path_References.Recent_Folders (Recent, 2).Length = 2, "at most as many as asked");
            Ada.Directories.Delete_File (Join (Join (Root, "one"), "note.txt"));
         end;
         Window.Tabs.Append (Kept_At (Join (Root, "one")));
         Window.Tabs.Append (Kept_At (Join (Root, "two")));
         Window.Tabs.Append (Kept_At (Join (Root, "three")));
         Window.Active := 3;
         Kept.Append (Window);
         Window := (others => <>);
         Window.Tabs.Append (Kept_At (Join (Root, "one")));
         Kept.Append (Window);
         --  A split window keeps its right pane's tabs, and which pane was in use.
         declare
            Split : Files.Session.Saved_Tabs;
         begin
            Split.Tabs.Append (Kept_At (Join (Root, "one")));
            Split.Pane_Tabs.Append (Kept_At (Join (Root, "two")));
            Split.Pane_Tabs.Append (Kept_At (Join (Root, "three")));
            Split.Pane_Active := 2;
            --  An open tab is kept with all a closed one is.
            for Tab of Split.Pane_Tabs loop
               Tab.Back.Append (To_Unbounded_String (Root));
               Tab.Forward.Append (To_Unbounded_String (Join (Root, "one")));
               Tab.Selected.Append (To_Unbounded_String (To_String (Tab.Path) & "/item"));
               Tab.Primary := Tab.Selected.First_Element;
               Tab.Scroll := 4;
            end loop;
            Split.Pane_Focused := True;
            Split.Closed.Append
              (Files.Session.Closed_Folder'
                 (Kept =>
                    (Path     => To_Unbounded_String ("/with:colon"),
                     Back     => Files.Types.String_Vectors.To_Vector (To_Unbounded_String ("/b=1"), 2),
                     Forward  => Files.Types.String_Vectors.To_Vector (To_Unbounded_String ("/f"), 1),
                     Selected => Files.Types.String_Vectors.To_Vector (To_Unbounded_String ("/with:colon/s"), 1),
                     Primary  => To_Unbounded_String ("/with:colon/s"),
                     Scroll   => 7),
                  Place => 2));
            Files.Session.Save (Settings_File, Files.Session.Window_Vectors.To_Vector (Split, 1));
            Read := Files.Session.Take (Settings_File);
            Assert (Read.Length = 1 and then Read (1).Tabs.Length = 1 and then Read (1).Pane_Tabs.Length = 2
                    and then Read (1).Pane_Active = 2 and then Read (1).Pane_Focused
                    and then To_String (Read (1).Pane_Tabs (2).Path) = Join (Root, "three"),
                    "both panes' tabs come back, with the pane in use");
            declare
               use type Files.Model.Tabs.Kept_Vectors.Vector;
            begin
               Assert (Read (1).Tabs = Split.Tabs and then Read (1).Pane_Tabs = Split.Pane_Tabs,
                       "each with its selection, scroll position, Back and Forward");
            end;
            Assert (Read (1).Closed.Length = 1 and then Read (1).Closed (1).Place = 2
                    and then To_String (Read (1).Closed (1).Kept.Path) = "/with:colon", "and the tabs closed in it");
            declare
               use type Files.Session.Closed_Vectors.Vector;
               use type Files.Session.Closed_Folder;
               Large : Files.Session.Saved_Tabs := Split;
            begin
               Assert (Read (1).Closed = Split.Closed, "with their selection, scroll position, Back and Forward");
               --  More selected than a session holds: that alone is left out.
               Large.Closed (1).Kept.Selected :=
                 Files.Types.String_Vectors.To_Vector (To_Unbounded_String ("/with:colon/a long enough name"), 60_000);
               Large.Closed.Append (Split.Closed.First_Element);
               Read := Files.Session.Testing.Parse
                 (Files.Session.Testing.Text_Of (Files.Session.Window_Vectors.To_Vector (Large, 1)));
               Assert (Read (1).Closed.Length = 2 and then Read (1).Closed (2) = Split.Closed (1)
                       and then Read (1).Closed (1).Kept.Selected.Is_Empty
                       and then Read (1).Closed (1).Kept.Back.Length = 2,
                       "a selection too large is left out, the rest kept");
            end;
            Read := Files.Session.Testing.Parse
              ("window" & ASCII.LF & "tab=/a" & ASCII.LF & "closed=x:/b" & ASCII.LF & "closed=:/c" & ASCII.LF
               & "closed=1:" & ASCII.LF & "closed=0:/d" & ASCII.LF & "scroll=3");
            Assert (Read (1).Tabs (1).Scroll = 0, "what follows one is no other tab's");
            Assert (Read (1).Closed.Is_Empty, "a closed tab without a place or folder is passed over");
            Read := Files.Session.Testing.Parse ("window" & ASCII.LF & "tab=/a" & ASCII.LF & "pane" & ASCII.LF
                                                 & "active=5" & ASCII.LF & "tab=/b" & ASCII.LF & "focus=pane");
            Assert (Read.Length = 1 and then To_String (Read (1).Pane_Tabs (1).Path) = "/b"
                    and then Read (1).Pane_Active = 1 and then Read (1).Pane_Focused and then Read (1).Active = 1,
                    "a pane's shown tab out of range is its first");
         end;
         Files.Session.Save (Settings_File, Kept);
         Read := Files.Session.Take (Settings_File);
         Assert (Read.Length = 2 and then Read (1).Tabs.Length = 3 and then Read (1).Active = 3
                 and then To_String (Read (1).Tabs (2).Path) = Join (Root, "two")
                 and then Read (2).Tabs.Length = 1, "the windows and their tabs come back in order");
         declare
            One_Refused : Files.Session.Window_Vectors.Vector := Kept;
         begin
            --  A name longer than any host looks up: refused, not absent.
            One_Refused (1).Tabs (2).Path := To_Unbounded_String (Join (Root, [1 .. 5_000 => 'x']));
            Files.Session.Save (Settings_File, One_Refused);
            Read := Files.Session.Take (Settings_File);
            Assert (Read.Length = 2 and then Read (1).Tabs.Length = 2,
                    "a folder the host will not look at costs its own tab only");
         end;
         Assert (Files.Session.Take (Settings_File).Is_Empty, "taken once: a second start opens as a plain one");
         --  While files runs: a copy of its own, opened again only when it was left behind.
         declare
            First, Second, None : Files.Session.Running_Copy;
            First_Path  : constant String := Files.Session.Testing.Copy_Path (Settings_File, 1);
            Second_Path : constant String := Files.Session.Testing.Copy_Path (Settings_File, 2);
            One_Window  : constant Files.Session.Window_Vectors.Vector :=
              Files.Session.Window_Vectors.To_Vector (Kept (2), 1);
            function There (Path : String) return Boolean renames Ada.Directories.Exists;
         begin
            Files.Session.Note_Open (First, Settings_File, Kept);
            Assert (not There (First_Path), "what still changes is not written");
            Files.Session.Note_Open (First, Settings_File, Kept);
            Assert (There (First_Path), "what stayed is");
            for Call in 1 .. 2 loop
               Files.Session.Note_Open (Second, Settings_File, One_Window);
               Files.Session.Note_Open (None, "", Kept);
            end loop;
            Assert (There (Second_Path), "another files has a copy of its own");
            Assert (Files.Session.Take (Settings_File).Is_Empty
                    and then There (First_Path) and then There (Second_Path),
                    "one of a files still running is left to it");
            --  Less open than before: nothing of the longer text is left.
            for Call in 1 .. 2 loop
               Files.Session.Note_Open (First, Settings_File, One_Window);
            end loop;
            Files.Session.End_Copy (Second);
            Assert (not There (Second_Path), "a files that ends by itself takes its copy along");
            Files.Session.Testing.Abandon (First);
            Read := Files.Session.Take (Settings_File);
            Assert (Read.Length = 1 and then Read (1).Tabs.Length = 1
                    and then To_String (Read (1).Tabs (1).Path) = To_String (Kept (2).Tabs (1).Path),
                    "one left behind is opened again");
            Assert (not There (First_Path) and then Files.Session.Take (Settings_File).Is_Empty, "once");
            for Call in 1 .. 2 loop
               Files.Session.Note_Open (Second, Settings_File, Kept);
            end loop;
            Files.Session.Note_Open (Second, Settings_File, Files.Session.Window_Vectors.Empty_Vector);
            Assert (not There (First_Path), "with no window open there is nothing to open again");
         end;
         --  A start with no folder named opens them, each window with its
         --  other tabs to follow; --new-window or a folder named does not.
         Files.Session.Save (Settings_File, Kept);
         declare
            Started : constant Files.Application.Startup_Result :=
              Files.Application.Testing.Resolve_Startup
                (Files.Types.String_Vectors.Empty_Vector, Settings_File, Restore => True);
         begin
            Assert (Started.Windows.Length = 2 and then Started.Windows (1).Restore_Tabs.Length = 3
                    and then Started.Windows (1).Restore_Active = 3
                    and then Started.Windows (2).Restore_Tabs.Length = 1, "a start opens the session's windows");
         end;
         --  One window with one tab opens again too, and what was closed in it.
         Window.Closed.Append
           (Files.Session.Closed_Folder'
              (Kept => (Path => To_Unbounded_String (Join (Root, "two")), others => <>), Place => 2));
         Files.Session.Save (Settings_File, Files.Session.Window_Vectors.To_Vector (Window, 1));
         declare
            Started : constant Files.Application.Startup_Result :=
              Files.Application.Testing.Resolve_Startup
                (Files.Types.String_Vectors.Empty_Vector, Settings_File, Restore => True);
         begin
            Assert (Started.Windows.Length = 1 and then To_String (Started.Windows (1).Path) = Join (Root, "one")
                    and then Started.Windows (1).Restore_Tabs.Length = 1
                    and then Started.Windows (1).Restore_Closed.Length = 1,
                    "a start opens the one folder open last time, its closed tabs to open again");
         end;
         Files.Session.Save (Settings_File, Kept);
         Assert (Files.Application.Testing.Resolve_Startup
                   (Files.Types.String_Vectors.Empty_Vector, Settings_File, Restore => False).Windows.Length = 1,
                 "a new window opens on its own");
         Ada.Directories.Delete_Directory (Join (Root, "two"));
         Read := Files.Session.Take (Settings_File);
         Assert (Read (1).Tabs.Length = 2 and then Read (1).Active = 2
                 and then To_String (Read (1).Tabs (2).Path) = Join (Root, "three"),
                 "a folder gone is left out, and the shown tab follows");
         Files.Session.Save (Settings_File, Kept);
         Ada.Directories.Delete_Directory (Join (Root, "three"));
         Ada.Directories.Delete_Directory (Join (Root, "one"));
         Assert (Files.Session.Take (Settings_File).Is_Empty, "a window with no folder left is left out");
         Read := Files.Session.Testing.Parse ("junk" & ASCII.LF & "active=x" & ASCII.CR & ASCII.LF & "tab=/a" & ASCII.CR
                                      & ASCII.LF & "tab=/b" & ASCII.LF & "window" & ASCII.LF & "window" & ASCII.LF
                                      & "active=2" & ASCII.LF & "tab=/c");
         Assert (Read.Length = 2 and then To_String (Read (1).Tabs (1).Path) = "/a"
                 and then To_String (Read (1).Tabs (2).Path) = "/b" and then Read (1).Active = 1
                 and then To_String (Read (2).Tabs (1).Path) = "/c" and then Read (2).Active = 1,
                 "a file edited elsewhere still reads; an empty window and a shown tab out of range are passed over");
      end;
      --  A tab dragged: the model knows where it would go, for the bar.
      Files.Controller.Show_Tab_Drag (Model, 2, False);
      Assert (Files.Model.Tab_Drag_Target (Model) = 2 and then not Files.Model.Tab_Drag_Window (Model),
              "the bar marks where the tab would go");
      Files.Controller.Show_Tab_Drag (Model, 0, True);
      Assert (Files.Model.Tab_Drag_Target (Model) = 0 and then Files.Model.Tab_Drag_Window (Model),
              "or that it would go into a window of its own");
      Files.Controller.Show_Tab_Drag (Model, 0, False);
      pragma Unreferenced (Routed);
   end Test_Window_Tabs;

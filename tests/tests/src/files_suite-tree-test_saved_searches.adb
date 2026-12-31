with Files.Commands.Status;
with Files.Filter_Terms;
with Files.Input_Actions;
with Files.Model.Command_Palette;
with Files.Model.Context_Menu;
with Files.Model.Filtering;
with Files.Model.Jobs;
with Files.Model.Search_Bar;
with Files.Model.Tree_Panel;
with Files.Operations.Tree;
with Files.Settings.Path_References;
with Files.Rendering.Layouts;
with Files.Rendering.Layouts.Tree;
with Files.Search_Bar;
with Files.Settings.Saved_Searches;
with Files_Suite.Listings;
with Files_Suite.Support.Disk;
separate (Files_Suite.Tree)
   --  Saved searches as a window has them: the bar's Save button asks for a
   --  name and replaces another search only when told to; the drive selector
   --  and the tree list it, and choosing it goes to its folder and searches
   --  again; the tree's right-click menu renames and removes it; a tree a
   --  folder is chosen in leaves it out; and a folder that is gone is said.
   procedure Test_Saved_Searches (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      use type Files.Filter_Terms.Choices;
      use type Files.Filter_Terms.Search_Place;
      use type Files.File_System_Types.Root_Kind;
      use type Files.Input_Actions.Right_Click_Target;
      use type Files.Model.Prompt_Kind;
      use type Files.Types.Sort_Field;
      use type Files.UI_Types.Context_Menu_Target;
      package Disk renames Files_Suite.Support.Disk;
      package Saved renames Files.Settings.Saved_Searches;
      Dir      : constant String := Disk.Join (Disk.Root, "saved-search");
      Path     : constant String := Disk.Join (Disk.Root, "searches.conf");
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Result   : Files.Interaction.Interaction_Result;
      Below    : Files.Filter_Terms.Choices;

      function Name_At (Index : Positive) return String is (To_String (Settings.Searches (Index).Name));

      procedure Press (Key : Guikit.Input.Key_Code) is
      begin
         Files.Interaction.Handle_Key (Model, Settings, Path, Key, Result => Result);
      end Press;

      procedure Run (Command : Files.Commands.Command_Id) is
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Settings, Path, (Kind => Files.Input_Actions.Command_Input_Action, Command => Command),
            Guikit.Input.No_Modifiers, Result);
      end Run;

      procedure Ask_To_Save is
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Settings, Path,
            (Kind           => Files.Input_Actions.Search_Control_Input_Action,
             Search_Control => Files.Search_Bar.Save_Button),
            Guikit.Input.No_Modifiers, Result);
         Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Save_Search,
                 "the Save button asks for a name");
      end Ask_To_Save;

      --  The tree's node of a saved search; 0 when it shows none of that name.
      function Node_Of (Name : String) return Natural is
      begin
         for Row of Files.Model.Tree_Panel.Visible_Rows (Model) loop
            if To_String (Row.Path) = Files.Folder_Tree.Search_Node (Name) then
               Assert (not Row.Has_Children, "a saved search has nothing to expand");
               return Row.Node_Index;
            end if;
         end loop;
         return 0;
      end Node_Of;

      --  The search below Dir has run: its folder, words and results shown.
      procedure Assert_Searched (What : String) is
      begin
         Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, What);
         Files_Suite.Support.Assert_Equal (Files.Model.Current_Path (Model), Dir, What & ": its folder is shown");
         Assert (Files.Model.Filtering.Filter_Text (Model) = "needle"
                 and then Files.Model.Filtering.Choices_Of (Model) = Below
                 and then Files.Model.Search_Bar.Is_Open (Model),
                 What & ": the field and the bar are as they were");
         Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 2, What & ": it has searched again");
      end Assert_Searched;

      procedure Assert_Sorted (Field : Files.Types.Sort_Field; Ascending : Boolean; What : String) is
      begin
         Assert (Files.Model.Sort_Field_Of (Model) = Field and then Files.Model.Sort_Is_Ascending (Model) = Ascending,
                 What);
      end Assert_Sorted;

      procedure Go_Elsewhere is
      begin
         Load := Files_Suite.Listings.Load_Directory (Disk.Root, Settings);
         Files.Model.Navigate_To (Model, Disk.Root, Load.Items);
         Assert (Files.Model.Filtering.Filter_Text (Model) = "", "another folder starts with no filter");
      end Go_Elsewhere;

      --  The tree's node of the suite's folder, a favorite.
      function Root_Node return Natural is
      begin
         for Row of Files.Model.Tree_Panel.Visible_Rows (Model) loop
            if Row.Depth = 0 and then To_String (Row.Path) = Disk.Root then
               return Row.Node_Index;
            end if;
         end loop;
         return 0;
      end Root_Node;

      procedure Assert_Open (What : String) is
      begin
         Assert
           (Files.Model.Tree_Panel.Node_Is_Expanded (Model, Root_Node)
            and then (for some Row of Files.Model.Tree_Panel.Visible_Rows (Model) =>
                        Row.Depth = 1 and then To_String (Row.Path) = Dir),
            "the folder's own folders are shown " & What);
      end Assert_Open;

      --  Right-click the tree's row of a saved search, through the frame.
      procedure Open_Menu_On (Name : String) is
         Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
         --  A window as high as the host's drives need, the searches below them.
         Height   : constant Positive :=
           Window_H + Natural (Files.Model.Tree_Panel.Visible_Rows (Model).Length) * 4 * Line;
         Layout   : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Window_W, Height, Line);
         Node     : constant Natural := Node_Of (Name);
      begin
         for Row of Files.Rendering.Layouts.Tree.Calculate_Tree_Row_Layout
           (Snapshot, Files.Rendering.Layouts.Calculate_Tree_Panel_Layout (Snapshot, Layout, Line), Line)
         loop
            if Row.Node_Index = Node then
               declare
                  Action : constant Files.Input_Actions.Input_Action :=
                    Files.Events.Translate_Right_Click
                      (Snapshot, Row.X + Row.Width / 2, Row.Y + Row.Height / 2, Window_W, Height, Line);
               begin
                  Assert (Action.Clicked_On = Files.Input_Actions.On_Saved_Search, "the row is a saved search's");
                  Files.Interaction.Apply_Input_Action
                    (Model, Settings, Path, Action, Guikit.Input.No_Modifiers, Result);
               end;
            end if;
         end loop;
         Assert (Files.Model.Context_Menu.Is_Open (Model)
                 and then Files.Model.Context_Menu.Target_Of (Model) = Files.UI_Types.Context_Menu_Search
                 and then Files.Model.Tree_Panel.Highlighted_Search (Model) = Name,
                 "its menu opens, " & Name & " highlighted");
      end Open_Menu_On;

      procedure Choose_In_Menu (Command : Files.Commands.Command_Id) is
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Settings, Path,
            (Kind => Files.Input_Actions.Context_Menu_Command_Input_Action, Menu_Command => Command),
            Guikit.Input.No_Modifiers, Result);
      end Choose_In_Menu;
   begin
      Disk.Reset_Root;
      Ada.Directories.Create_Path (Disk.Join (Dir, "inner"));
      Disk.Write_File (Disk.Join (Dir, "needle.txt"), "a");
      Disk.Write_File (Disk.Join (Dir, "plain.txt"), "b");
      Disk.Write_File (Disk.Join (Disk.Join (Dir, "inner"), "needle-too.txt"), "c");
      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Disk.Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);

      --  Nothing asked for, nothing to save.
      Files.Model.Search_Bar.Show (Model);
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Save_Search_Command, Model),
              "with nothing asked for there is nothing to save");
      Files.Model.Filtering.Set_Filter (Model, "needle");
      Below := (Place => Files.Filter_Terms.Search_Place'Succ (Files.Filter_Terms.This_Folder), others => <>);
      Files.Model.Filtering.Choose (Model, Below);

      --  The name suggested is what was typed; Enter saves under it.
      Ask_To_Save;
      Files_Suite.Support.Assert_Equal
        (Files.Model.Command_Palette.Query (Model), "needle", "the words typed are suggested");
      Files.Model.Command_Palette.Set_Query (Model, "  ");
      Press (Guikit.Input.Key_Return);
      Assert (Settings.Searches.Is_Empty and then Files.Model.Command_Palette.Is_Open (Model),
              "blanks are no name");
      Files.Model.Command_Palette.Set_Query (Model, " root.home ");
      Press (Guikit.Input.Key_Return);
      Assert (not Files.Model.Command_Palette.Is_Open (Model) and then Natural (Settings.Searches.Length) = 1
              and then Name_At (1) = "root.home" and then To_String (Settings.Searches (1).Folder) = Dir
              and then Settings.Searches (1).Choice = Below,
              "it is saved, with the folder and all that was chosen");
      Assert (Ada.Directories.Exists (Path), "in the settings file");

      --  A name that is taken: Enter alone replaces nothing.
      Files.Model.Filtering.Set_Filter (Model, "plain");
      Ask_To_Save;
      Files.Model.Command_Palette.Set_Query (Model, "root.home");
      Press (Guikit.Input.Key_Return);
      Assert (Files.Model.Command_Palette.Is_Open (Model) and then To_String (Settings.Searches (1).Words) = "needle",
              "Enter alone replaces no search");
      Press (Guikit.Input.Key_Down);
      Press (Guikit.Input.Key_Return);
      Assert (not Files.Model.Command_Palette.Is_Open (Model) and then Natural (Settings.Searches.Length) = 1
              and then To_String (Settings.Searches (1).Words) = "plain",
              "the row below replaces it");
      Files.Model.Filtering.Set_Filter (Model, "needle");
      Ask_To_Save;
      Files.Model.Command_Palette.Set_Query (Model, "Other");
      Press (Guikit.Input.Key_Return);
      Files_Suite.Support.Assert_Equal (Name_At (2), "Other", "a second one is kept beside it");
      Assert (Settings.Searches (2).Sorted and then Settings.Searches (2).Sort = Files.Types.Sort_Name
              and then Settings.Searches (2).Ascending,
              "each with the sorting it was saved in");

      --  From the drive selector, below everything else.
      Go_Elsewhere;
      Run (Files.Commands.Select_Drive_Command);
      declare
         Last  : constant Positive := Files.Model.Root_Selector.Count (Model);
         Shown : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
      begin
         Assert (Files.Model.Root_Selector.Kind (Model, Last) = Files.File_System_Types.Root_Search
                 and then Shown.Roots (Last).Is_Search and then To_String (Shown.Roots (Last).Label) = "Other"
                 and then To_String (Shown.Roots (Last - 1).Label) = "root.home",
                 "the selector lists the saved searches last, each by its own name");
         --  In a window as high as the host's drives need, the searches last.
         Assert
           ((for some Icon of
               Files.Rendering.Build_Frame_Commands (Shown, Window_W, Window_H + Last * 4 * Line, Line).Icons =>
              Icon.Overlay and then To_String (Icon.Icon_Id) = "saved-search"
              and then Icon.Thumbnail_Width = Icon.Size
              and then (for some Pixel in 1 .. Icon.Size * Icon.Size =>
                          Icon.Thumbnail_Pixels.Element (Pixel * 4) not in 0 | 255)),
            "their glyph is a picture of its own size, its edges smoothed");
         Files.Interaction.Apply_Input_Action
           (Model, Settings, Path, (Kind => Files.Input_Actions.Root_Click_Input_Action, Root_Index => Last),
            Guikit.Input.No_Modifiers, Result);
      end;
      Assert (not Files.Model.Root_Selector.Is_Open (Model), "choosing one closes the selector");
      Assert_Searched ("from the selector");

      --  From the tree.
      Go_Elsewhere;
      Run (Files.Commands.Toggle_Folder_Tree_Command);
      Files_Suite.Support.Discard (Files.Controller.Toggle_Tree_Node (Model, Settings, Node_Of ("Other")));
      Files_Suite.Support.Discard (Files.Controller.Activate_Tree_Node (Model, Settings, Node_Of ("Other")));
      Assert_Searched ("from the tree");

      --  A folder open in the tree stays open, whatever becomes of the
      --  searches and the favorites beside it.
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Disk.Root);
      Files.Operations.Tree.Seed_Tree (Model, Settings);
      Files.Model.Tree_Panel.Set_Children
        (Model, Root_Node,
         [(Path => To_Unbounded_String (Dir), Name => To_Unbounded_String ("saved-search"))]);
      Files.Model.Tree_Panel.Set_Expanded (Model, Root_Node, True);
      Assert_Open ("once it is expanded");
      Files.Model.Filtering.Set_Filter (Model, "more");
      Ask_To_Save;
      Press (Guikit.Input.Key_Return);
      Assert (Name_At (3) = "more" and then Node_Of ("more") > 0, "a third search is saved, and in the tree");
      Assert_Open ("as a search is saved");
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Dir);
      Files.Operations.Tree.Seed_Tree (Model, Settings);
      Assert_Open ("as a favorite is added");
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Dir);
      Files.Operations.Tree.Seed_Tree (Model, Settings);
      Assert_Open ("as one is taken out");
      Saved.Remove (Settings, "more");
      Files.Operations.Tree.Seed_Tree (Model, Settings);
      Assert (Node_Of ("more") = 0, "the third search is gone again");
      Assert (Files.Model.Tree_Panel.Visible_Rows (Model).Last_Element.Node_Index = Node_Of ("Other"),
              "the roots stay in their order, the searches last");

      --  Its menu renames it, and the tree follows.
      Open_Menu_On ("Other");
      Choose_In_Menu (Files.Commands.Rename_Saved_Search_Command);
      Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Rename_Search
              and then Files.Model.Command_Palette.Query (Model) = "Other",
              "Rename asks for the name, the old one there to change");
      Files.Model.Command_Palette.Set_Query (Model, "root.home");
      Press (Guikit.Input.Key_Return);
      Assert (Files.Model.Command_Palette.Is_Open (Model) and then Name_At (2) = "Other",
              "it is not given a name another has");
      Files.Model.Command_Palette.Set_Query (Model, "Renamed");
      Press (Guikit.Input.Key_Return);
      Assert (Name_At (2) = "Renamed" and then Node_Of ("Renamed") > 0 and then Node_Of ("Other") = 0,
              "it is renamed, in the tree too");
      Assert_Open ("as a search is renamed");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Tree_Panel.Highlighted_Search (Model), "Renamed", "and stays highlighted");

      --  A folder is chosen in a tree without them.
      Files.Model.Tree_Panel.Begin_Pick (Model, Files.Model.Pick_Copy, Files.Types.String_Vectors.Empty_Vector, Dir);
      Assert (Node_Of ("Renamed") = 0, "a saved search is no place to copy to");
      Files.Model.Tree_Panel.End_Pick (Model);
      Assert (Node_Of ("Renamed") > 0, "it is back once the folder is chosen");

      Open_Menu_On ("root.home");
      Choose_In_Menu (Files.Commands.Remove_Saved_Search_Command);
      Assert (Natural (Settings.Searches.Length) = 1 and then Name_At (1) = "Renamed"
              and then Node_Of ("root.home") = 0,
              "Remove takes it out, and no other");
      Assert_Open ("as a search is removed");

      --  It is sorted as it was when it was saved, and the window's own
      --  sorting comes back after it, the settings never changed.
      Go_Elsewhere;
      Files.Model.Borrow_Sort (Model, Files.Types.Sort_Size, Ascending => False);
      Files.Model.Filtering.Set_Filter (Model, "size");
      Ask_To_Save;
      Press (Guikit.Input.Key_Return);
      Assert (Settings.Searches (2).Sort = Files.Types.Sort_Size and then not Settings.Searches (2).Ascending,
              "a search keeps the sorting and its direction");
      Go_Elsewhere;
      Assert_Sorted (Files.Types.Sort_Name, True, "the folder left, the window's own sorting is back");
      Files_Suite.Support.Discard (Files.Controller.Activate_Tree_Node (Model, Settings, Node_Of ("size")));
      Assert_Sorted (Files.Types.Sort_Size, False, "opened, it is sorted as it was saved");
      Files.Model.Apply_Sort (Model, Files.Types.Sort_Kind, Ascending => False);
      Assert_Sorted (Files.Types.Sort_Size, False, "a sorting shared by another window does not change it");
      Files.Model.Filtering.Clear_Filter (Model);
      Assert_Sorted (Files.Types.Sort_Kind, False, "the search cleared, that one is used");
      Files.Model.Apply_Sort (Model, Files.Types.Sort_Name, Ascending => True);
      Files_Suite.Support.Discard (Files.Controller.Activate_Tree_Node (Model, Settings, Node_Of ("size")));
      Assert (Settings.Sort_Field_Value = Files.Types.Sort_Name and then Settings.Sort_Ascending,
              "the sorting in the settings is not the search's");
      Run (Files.Commands.Sort_By_Type_Command);
      Assert (Settings.Sort_Field_Value = Files.Types.Sort_Type, "one chosen among its results is the window's own");
      Go_Elsewhere;
      Assert_Sorted (Files.Types.Sort_Type, True, "and stays");
      Settings.Searches (2).Sorted := False;
      Files_Suite.Support.Discard (Files.Controller.Activate_Tree_Node (Model, Settings, Node_Of ("size")));
      Assert_Sorted (Files.Types.Sort_Type, True, "a search that says no sorting leaves it alone");
      Saved.Remove (Settings, "size");

      --  One whose words name a folder searches there, the bar's own choice
      --  being the shown folder.
      Go_Elsewhere;
      Files.Model.Filtering.Set_Filter (Model, "in:" & Dir & " x");
      Ask_To_Save;
      Files.Model.Command_Palette.Set_Query (Model, "placed");
      Press (Guikit.Input.Key_Return);
      Go_Elsewhere;
      Files_Suite.Support.Discard (Files.Controller.Activate_Tree_Node (Model, Settings, Node_Of ("placed")));
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "a search for an in: folder runs as it opens");
      Go_Elsewhere;
      Saved.Remove (Settings, "placed");

      --  A window started on one, from the menu of the program's icon.
      Go_Elsewhere;
      Files.Controller.Start_Saved_Search (Model, Settings, Path, "Renamed");
      Files_Suite.Support.Assert_Equal (Files.Model.Current_Path (Model), Dir, "it starts in the search's folder");
      Assert (Files.Model.Last_Error_Key (Model) = "", "and says nothing");
      Go_Elsewhere;
      Files.Controller.Start_Saved_Search (Model, Settings, Path, "No longer there");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.search.missing", "a name no search has is said");
      Files_Suite.Support.Assert_Equal (Files.Model.Current_Path (Model), Disk.Root, "and the window stays");

      --  Its folder gone, it says so and nothing else changes.
      Go_Elsewhere;
      Ada.Directories.Delete_Tree (Dir);
      Files_Suite.Support.Discard (Files.Controller.Activate_Tree_Node (Model, Settings, Node_Of ("Renamed")));
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.search.folder", "a folder that is gone is said");
      Files_Suite.Support.Assert_Equal (Files.Model.Current_Path (Model), Disk.Root, "the window stays where it was");
      Assert (Saved.Index_Of (Settings, "Renamed") = 1, "the search is kept: the folder may come back");
   end Test_Saved_Searches;

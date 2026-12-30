with Files.Commands.Status;
with Files.Filter_Terms;
with Files.Input_Actions;
with Files.Model.Filtering;
with Files.Model.Jobs;
with Files.Model.Search_Bar;
with Files.Rendering.Layouts.Search_Bar;
with Files.Search_Bar;
with Files.UI_Types;
with Files_Suite.Listings;
with Files_Suite.Operations_Support;
with Files_Suite.Support.Disk;
separate (Files_Suite.Text_Input)
   procedure Test_Search_Bar (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Bar renames Files.Rendering.Layouts.Search_Bar;
      use type Files.Filter_Terms.Choices;
      use type Files.Filter_Terms.Search_Place;
      use type Files.Search_Bar.Control;
      Dir      : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "search-bar");
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Result   : Files.Interaction.Interaction_Result;
      Ctrl_Shift : constant Guikit.Input.Modifier_Set :=
        [Guikit.Input.Control_Key | Guikit.Input.Shift_Key => True, others => False];
      Shift    : constant Guikit.Input.Modifier_Set := [Guikit.Input.Shift_Key => True, others => False];

      function Shown return Files.Rendering.View_Snapshot is (Files.Rendering.Build_Snapshot (Model, Settings));

      procedure Click (X, Y : Natural; Kind : Files.Input_Actions.Input_Action_Kind; What : String) is
         Snapshot : constant Files.Rendering.View_Snapshot := Shown;
         Action   : constant Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Click
             (Snapshot, Files.Rendering.Build_Frame_Commands (Snapshot, Window_W, Window_H, Line),
              X, Y, Window_W, Window_H, Line_Height => Line);
      begin
         Files_Suite.Support.Assert_Equal (Action.Kind, Kind, What);
         Files.Interaction.Apply_Input_Action (Model, Settings, "", Action, Guikit.Input.No_Modifiers, Result);
      end Click;

      function Place (Which : Files.Search_Bar.Control) return Bar.Control_Place is
        (Bar.Shown_Places (Shown, Window_W, Line) (Which));

      procedure Click_Control
        (Which : Files.Search_Bar.Control;
         Kind  : Files.Input_Actions.Input_Action_Kind := Files.Input_Actions.Search_Control_Input_Action)
      is
         Item : constant Bar.Control_Place := Place (Which);
      begin
         Click (Item.X + Item.Width / 2, Item.Y + Item.Height / 2, Kind, Which'Image & " is clicked");
      end Click_Control;

      procedure Choose (Which : Files.Search_Bar.Menu; Option : Positive) is
         Menu : Bar.Menu_Place;
      begin
         Click_Control (Which);
         Assert (Files.Model.Search_Bar.Menu_Is_Open (Model), Which'Image & " opens its menu");
         Menu := Bar.Menu_Place_Of
           (Shown, Files.Rendering.Layouts.Calculate_Layout (Shown, Window_W, Window_H, Line), Line);
         Assert (Menu.Row_Count = Files.Search_Bar.Option_Count (Which) and then Menu.Width >= Place (Which).Width,
                 "with a row for each option, as wide as its box");
         Click (Menu.X + 4, Menu.Rows_Y + (Option - 1) * Menu.Row_Height + 2,
                Files.Input_Actions.Search_Option_Input_Action, "an option is clicked");
         Assert (not Files.Model.Search_Bar.Menu_Is_Open (Model)
                 and then Files.Search_Bar.Chosen (Files.Model.Filtering.Choices_Of (Model), Which) = Option,
                 Which'Image & " has the option chosen, and closes");
      end Choose;

      procedure Press
        (Key : Guikit.Input.Key_Code; Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) is
      begin
         Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Key, Modifiers));
      end Press;

      procedure Assert_Shown (Count : Natural; What : String) is
      begin
         Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), Count, What);
      end Assert_Shown;

      Plain_Top : Natural;
   begin
      --  Every option has its text, and choosing one is choosing it alone.
      for Which in Files.Search_Bar.Menu loop
         for Option in 1 .. Files.Search_Bar.Option_Count (Which) loop
            declare
               Key : constant String := Files.Search_Bar.Option_Key (Which, Option);
            begin
               Assert (Files.Localization.Text (Key) /= Key, Key & " is in the catalog");
               Files_Suite.Support.Assert_Equal
                 (Files.Search_Bar.Chosen (Files.Search_Bar.Choosing ((others => <>), Which, Option), Which), Option,
                  Key & " is chosen");
            end;
         end loop;
      end loop;

      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Files_Suite.Support.Disk.Join (Dir, "inner"));
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Dir, "needle-name.txt"), "other body");
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Dir, "plain.txt"), "a needle inside");
      Files_Suite.Support.Disk.Write_File
        (Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Join (Dir, "inner"), "needle.png"), "no image");
      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Files_Suite.Support.Disk.Root);
      --  As the window runs: each search through its helper.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Plain_Top := Files.Rendering.Layouts.Calculate_Layout (Shown, Window_W, Window_H, Line).Main_Y;

      --  The button beside the filter field shows the bar, which takes its
      --  room from the view, and the field gets the keyboard.
      declare
         Toolbar : constant Guikit.Layout.Toolbar_Layout := Files.Rendering.Layouts.Main_Toolbar (Window_W, Line);
      begin
         Click (Files.Rendering.Layouts.Search_Bar_Button_X (Toolbar) + 3, Guikit.Layout.Toolbar_Input_Y (Line) + 3,
                Files.Input_Actions.Command_Input_Action, "the button is clicked");
      end;
      Assert (Files.Model.Search_Bar.Is_Open (Model)
              and then Files.Model.Focus (Model) = Files.UI_Types.Focus_Filter_Input,
              "the bar is shown, the field ready to type in");
      Assert (Files.Rendering.Layouts.Calculate_Layout (Shown, Window_W, Window_H, Line).Main_Y
              = Plain_Top + Bar.Height_Of (Shown, Window_W, Line),
              "the view starts under it");
      for Which in Files.Search_Bar.Control loop
         Assert (Place (Which).Width > 0 and then Place (Which).X + Place (Which).Width <= Window_W,
                 Which'Image & " is within the window");
      end loop;

      --  Its two last controls are toolbar buttons: a glyph each, named by
      --  what they do, the last one under the toolbar's last button.
      declare
         Toolbar : constant Guikit.Layout.Toolbar_Layout := Files.Rendering.Layouts.Main_Toolbar (Window_W, Line);
         Save    : constant Bar.Control_Place := Place (Files.Search_Bar.Save_Button);
         Reset   : constant Bar.Control_Place := Place (Files.Search_Bar.Reset_Button);
         Frame   : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Shown, Window_W, Window_H, Line);

         function Has_Glyph (Name : String; Where : Bar.Control_Place) return Boolean is
           (for some Icon of Frame.Icons =>
              Ada.Strings.Unbounded.To_String (Icon.Icon_Id) = Name and then Icon.X >= Where.X
              and then Icon.X + Icon.Size <= Where.X + Where.Width and then Icon.Y >= Where.Y
              and then Icon.Y + Icon.Size <= Where.Y + Where.Height);
      begin
         Files_Suite.Support.Assert_Equal
           (Reset.X, Files.Rendering.Layouts.Search_Bar_Button_X (Toolbar), "Reset is under the bar's own button");
         Files_Suite.Support.Assert_Equal (Save.X + Save.Width, Reset.X, "Save is right before it");
         Files_Suite.Support.Assert_Equal (Save.Width, Toolbar.Button_Width, "both as wide as a toolbar button");
         Assert (Has_Glyph ("toolbar-keep", Save) and then Has_Glyph ("toolbar-reset", Reset),
                 "each has its glyph");
      end;

      --  A narrow window has the controls in rows, none on another.
      declare
         Narrow : constant Bar.Control_Places := Bar.Shown_Places (Shown, 420, Line);
      begin
         Assert (Bar.Height_Of (Shown, 420, Line) > Bar.Height_Of (Shown, Window_W, Line), "it needs more rows");
         for One in Narrow'Range loop
            Assert (Narrow (One).X + Narrow (One).Width <= 420, One'Image & " stays in a narrow window");
            for Other in Narrow'Range loop
               Assert (One = Other or else Narrow (One).Y /= Narrow (Other).Y
                       or else Narrow (One).X + Narrow (One).Width <= Narrow (Other).X
                       or else Narrow (Other).X + Narrow (Other).Width <= Narrow (One).X,
                       One'Image & " lies clear of " & Other'Image);
            end loop;
         end loop;
         Assert (Narrow (Files.Search_Bar.Save_Button).Y = Narrow (Files.Search_Bar.Reset_Button).Y
                 and then Narrow (Files.Search_Bar.Save_Button).X < Narrow (Files.Search_Bar.Reset_Button).X,
                 "the two buttons at the end stay together");
      end;

      --  The shown folder's items, narrowed by the menus alone.
      Choose (Files.Search_Bar.Type_Menu, 2);
      Assert_Shown (1, "the folder alone is shown");
      Assert (Shown.Search_Is_Narrowed, "and the button says the search is narrowed");
      Choose (Files.Search_Bar.Type_Menu, 1);
      Assert_Shown (3, "any type shows all again");

      --  Further than the folder: the search runs as the place is chosen,
      --  again as another menu narrows it, and ends back at the folder.
      Files.Model.Filtering.Set_Filter (Model, "needle");
      Assert_Shown (1, "the folder has one of that name");
      Choose (Files.Search_Bar.Place_Menu, 2);
      Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, "the search in the subfolders");
      Assert_Shown (2, "the subfolder's is found too");
      Choose (Files.Search_Bar.Contents_Menu, 2);
      Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, "the search in the contents");
      Assert (Files.Model.Filtering.Search_Scope_Of (Model) = Files.UI_Types.Search_Contents,
              "the contents are searched");
      Assert_Shown (1, "the file with the word in it is found");
      Choose (Files.Search_Bar.Contents_Menu, 1);
      Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, "the search by name again");
      Choose (Files.Search_Bar.Type_Menu, 4);
      Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, "the search for images");
      Assert_Shown (1, "of the two, the picture");
      Choose (Files.Search_Bar.Place_Menu, 1);
      Files_Suite.Operations_Support.Await_View (Model, Settings);
      Assert (not Files.Model.Filtering.Search_Results_Are_Active (Model), "the folder is shown again");
      Assert (Files.Model.Filtering.Choices_Of (Model).Place = Files.Filter_Terms.This_Folder
              and then Files.Search_Bar.Chosen (Files.Model.Filtering.Choices_Of (Model),
                                                Files.Search_Bar.Type_Menu) = 4,
              "the other choices stand");

      --  The last button takes everything back, and is then off.
      Click_Control (Files.Search_Bar.Reset_Button);
      Assert (Files.Model.Filtering.Choices_Of (Model) = (others => <>)
              and then Files.Model.Filtering.Filter_Text (Model) = "",
              "everything is taken back");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Clear_Filter_Command, Model),
              "there is nothing more to take back");
      Assert_Shown (3, "all is shown");

      --  The pattern switch.
      Files.Model.Filtering.Set_Filter (Model, "^p.*txt$");
      Assert_Shown (0, "as words, that is no name here");
      Click_Control (Files.Search_Bar.Pattern_Switch);
      Assert_Shown (1, "as a regular expression it is one");
      Files.Model.Filtering.Set_Filter (Model, "(");
      Assert (Shown.Filter_Finds_Nothing, "an unfinished one is marked");
      Files.Model.Filtering.Clear_Filter (Model);

      --  A click beside an open menu closes it and does nothing else.
      Click_Control (Files.Search_Bar.Size_Menu);
      Click (Window_W / 2, Window_H / 2, Files.Input_Actions.Command_Input_Action, "a click beside the menu");
      Assert (not Files.Model.Search_Bar.Menu_Is_Open (Model) and then Files.Model.Search_Bar.Is_Open (Model),
              "the menu alone closes");

      --  By keyboard: Tab goes from the field into the bar, the arrows along
      --  it, and an open menu has the keys to itself.
      Files.Model.Focus_Filter_Input (Model);
      Press (Guikit.Input.Key_Tab);
      Assert (Files.Model.Search_Bar.Has_Keyboard (Model)
              and then Files.Model.Search_Bar.Focused (Model) = Files.Search_Bar.Control'First,
              "Tab leaves the field for the bar's first control");
      Press (Guikit.Input.Key_Tab);
      Press (Guikit.Input.Key_Right);
      Assert (Files.Model.Search_Bar.Focused (Model) = Files.Search_Bar.Type_Menu, "Tab and Right go along it");
      Press (Guikit.Input.Key_Return);
      Assert (Files.Model.Search_Bar.Menu_Is_Open (Model), "Enter opens the menu");
      Press (Guikit.Input.Key_Down);
      Press (Guikit.Input.Key_Return);
      Assert (Files.Search_Bar.Chosen (Files.Model.Filtering.Choices_Of (Model), Files.Search_Bar.Type_Menu) = 2
              and then not Files.Model.Search_Bar.Menu_Is_Open (Model),
              "Down and Enter choose its second option");
      Assert (Files.Model.Search_Bar.Has_Keyboard (Model), "the control keeps the keyboard");
      Files_Suite.Support.Discard (Files.Controller.Handle_Item_Click (Model, Settings, 1));
      Assert (not Files.Model.Search_Bar.Has_Keyboard (Model), "a click on an item gives the items the keyboard");
      Files.Model.Search_Bar.Give_Keyboard (Model, Files.Search_Bar.Type_Menu);
      Press (Guikit.Input.Key_Return);
      Press (Guikit.Input.Key_Escape);
      Assert (not Files.Model.Search_Bar.Menu_Is_Open (Model) and then Files.Model.Search_Bar.Is_Open (Model),
              "Escape closes the menu first");
      Press (Guikit.Input.Key_Tab, Shift);
      Press (Guikit.Input.Key_Tab, Shift);
      Press (Guikit.Input.Key_Tab, Shift);
      Assert (Files.Model.Focus (Model) = Files.UI_Types.Focus_Filter_Input, "Shift+Tab goes back to the field");

      --  Enter in the field searches where the query looks further.
      Files.Model.Filtering.Clear_Filter (Model);
      Files.Model.Filtering.Set_Filter (Model, "in:inner needle");
      Press (Guikit.Input.Key_Return);
      Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, "the search Enter runs");
      Assert_Shown (1, "the file in the folder named is found");
      Choose (Files.Search_Bar.Type_Menu, 3);
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "an option chosen searches there again");
      Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, "the search the option runs");
      Assert_Shown (1, "and finds it");

      --  Escape puts the bar away, what it chose standing; the shortcut
      --  brings it back.
      Press (Guikit.Input.Key_Escape);
      Assert (not Files.Model.Search_Bar.Is_Open (Model), "Escape closes the bar");
      Press (Guikit.Input.Key_F, Ctrl_Shift);
      Assert (Files.Model.Search_Bar.Is_Open (Model), "Control+Shift+F shows it");
      Press (Guikit.Input.Key_F, Ctrl_Shift);
      Assert (not Files.Model.Search_Bar.Is_Open (Model)
              and then Files.Model.Focus (Model) = Files.UI_Types.Focus_None,
              "and puts it away, the keyboard back with the items");
   end Test_Search_Bar;

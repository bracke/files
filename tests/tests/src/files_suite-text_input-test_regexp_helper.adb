with Ada.Strings.Unbounded;
with Guikit.Draw;
with Guikit.Layout;
with Files.Filter_Terms;
with Files.Input_Actions;
with Files.Localization;
with Files.Model.Field_Selection;
with Files.Model.Filtering;
with Files.Model.Regexp_Helper;
with Files.Model.Search_Bar;
with Files.Overlays;
with Files.Rendering.Layouts.Search_Bar;
with Files.Search_Bar;
with Files.UI_Types;
with Files_Suite.Listings;
with Files_Suite.Support.Disk;
separate (Files_Suite.Text_Input)
   procedure Test_Regexp_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      package Bar renames Files.Rendering.Layouts.Search_Bar;
      Dir      : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "regexp-helper");
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Result   : Files.Interaction.Interaction_Result;
      Shift    : constant Guikit.Input.Modifier_Set := [Guikit.Input.Shift_Key => True, others => False];

      Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text       : Guikit.Draw.Text_Command_Vectors.Vector;
      Nodes      : Guikit.Draw.Accessibility_Node_Vectors.Vector;

      function Shown return Files.Rendering.View_Snapshot is (Files.Rendering.Build_Snapshot (Model, Settings));

      --  Draw the helper as the window does.
      procedure Draw is
         Box : constant Guikit.Layout.Settings_Pane_Layout :=
           Files.Rendering.Layouts.Regexp_Helper_Region
             (Files.Rendering.Layouts.Calculate_Layout (Shown, Window_W, Window_H, Line), Line);
      begin
         Files.Overlays.Build_Regexp_Frame
           (Model, (Box.X, Box.Y, Box.Width, Box.Height, Window_W, Window_H, Line), Focused => True,
            Rectangles => Rectangles, Text => Text, Accessibility => Nodes);
      end Draw;

      procedure Click (X, Y : Natural) is
         Snapshot : constant Files.Rendering.View_Snapshot := Shown;
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Settings, "",
            Files.Events.Translate_Click
              (Snapshot, Files.Rendering.Build_Frame_Commands (Snapshot, Window_W, Window_H, Line),
               X, Y, Window_W, Window_H, Line_Height => Line),
            Guikit.Input.No_Modifiers, Result);
      end Click;

      --  Click the Nth control of that name.
      procedure Click_Named (Key : String; Nth : Positive := 1) is
         Name : constant String := Files.Localization.Text (Key);
         Seen : Natural := 0;
      begin
         Draw;
         for Node of Nodes loop
            if To_String (Node.Name) = Name
              and then Node.Role not in Guikit.Draw.Role_Static_Text | Guikit.Draw.Role_Pane
            then
               Seen := Seen + 1;
               if Seen = Nth then
                  Click (Node.X + Node.Width / 2, Node.Y + Node.Height / 2);
                  return;
               end if;
            end if;
         end loop;
         Assert (False, "no control named " & Name);
      end Click_Named;

      function Says (What : String) return Boolean is
      begin
         Draw;
         return (for some Command of Text => To_String (Command.Text) = What);
      end Says;

      procedure Press
        (Key : Guikit.Input.Key_Code; Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) is
      begin
         Files.Interaction.Handle_Key (Model, Settings, "", Key, Modifiers, Result);
      end Press;

      procedure Write (What : String) is
      begin
         Files.Interaction.Append_Text (Model, Settings, "", What, Result);
      end Write;

      function Expression return String is
        (To_String (Files.Model.Regexp_Helper.Draft_Of (Model).Expression));

      procedure Assert_Expression (Expected, What : String) is
      begin
         Files_Suite.Support.Assert_Equal (Expression, Expected, What);
      end Assert_Expression;

      procedure Open_Helper is
         Item : constant Bar.Control_Place :=
           Bar.Shown_Places (Shown, Window_W, Line) (Files.Search_Bar.Pattern_Helper);
      begin
         Click (Item.X + Item.Width / 2, Item.Y + Item.Height / 2);
         Assert (Files.Model.Regexp_Helper.Is_Open (Model), "the button opens the helper");
      end Open_Helper;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Dir, "plan (1).txt"), "x");
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Dir, "plan 2.txt"), "x");
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Dir, "bild.png"), "x");
      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Files_Suite.Support.Disk.Root);
      Files.Model.Search_Bar.Toggle (Model);

      --  It starts from what is typed, as plain text, ready to go on typing.
      Files.Model.Filtering.Set_Filter (Model, "plan (");
      Open_Helper;
      Assert (Files.Model.Focus (Model) = Files.UI_Types.Focus_Regexp_Helper
              and then Files.Model.Regexp_Helper.In_Text (Model),
              "the text's field has the keyboard");
      Assert (Says ("plan (") and then Says (Files.Localization.Text ("regexp.ok")), "the text is in it, and is valid");
      Press (Guikit.Input.Key_End);
      Write ("1");
      Assert_Expression ("plan \(1", "typed text goes on, its characters as they are");
      Assert (Says ("plan (1).txt"), "the names it matches are shown");
      Press (Guikit.Input.Key_Backspace);
      Assert_Expression ("plan \(", "and is edited as in any field");
      Files.Model.Field_Selection.Select_All (Model);
      Write ("plan");
      Assert_Expression ("plan", "what is selected is replaced");

      --  A block more, of another kind, chosen in its list; Escape closes
      --  the open list alone.
      Click_Named ("regexp.add");
      Click_Named ("regexp.block", 2);
      Assert (Files.Model.Regexp_Helper.List_Is_Open (Model), "the box opens its list");
      Press (Guikit.Input.Key_Escape);
      Assert (Files.Model.Regexp_Helper.Is_Open (Model) and then not Files.Model.Regexp_Helper.List_Is_Open (Model),
              "Escape closes the list and leaves the helper");
      Press (Guikit.Input.Key_Space);
      Press (Guikit.Input.Key_Down);
      Press (Guikit.Input.Key_Down);
      Press (Guikit.Input.Key_Down);
      Press (Guikit.Input.Key_Return);
      declare
         As_Second : constant String := Expression;
      begin
         Assert (As_Second'Length > 4 and then As_Second (As_Second'First .. As_Second'First + 3) = "plan",
                 "the second block stands after the first: " & As_Second);
         Click_Named ("regexp.up", 2);
         Assert (Expression'Length > 4 and then Expression (Expression'Last - 3 .. Expression'Last) = "plan",
                 "moved up it stands before it");
         Click_Named ("regexp.down", 1);
         Assert_Expression (As_Second, "and down it stands after it again");
      end;
      Click_Named ("regexp.remove", 2);
      Assert_Expression ("plan", "removed, it is gone");

      --  The expression is typed too; one that is wrong cannot be taken over.
      Click_Named ("regexp.expression");
      Files.Model.Field_Selection.Select_All (Model);
      Write ("pl(an");
      Assert (Says (Files.Localization.Text ("regexp.error.group_open", "position", "3")),
              "what is wrong is said, where");
      Assert (Says (Files.Localization.Text ("regexp.no_blocks")), "no blocks stand for it");
      Press (Guikit.Input.Key_Return);
      Assert (Files.Model.Regexp_Helper.Is_Open (Model), "Enter does not take it over");
      Files.Model.Field_Selection.Select_All (Model);
      Write ("^bild");
      Assert (not Says (Files.Localization.Text ("regexp.no_blocks")), "blocks stand for this one again");
      Click_Named ("regexp.sample");
      Write ("bild");
      Assert (Says (Files.Localization.Text ("regexp.sample.fits")), "the sample text is tried");

      --  Taken over, the filter asks for it with the switch on.
      Click_Named ("regexp.apply");
      Assert (not Files.Model.Regexp_Helper.Is_Open (Model), "the helper is closed");
      Files_Suite.Support.Assert_Equal (Files.Model.Filtering.Filter_Text (Model), "^bild", "the filter has it");
      Assert (Files.Model.Filtering.Choices_Of (Model).Pattern, "as a regular expression");
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 1, "and shows what it matches");

      --  Opened again it has the expression as blocks; closed, by its button
      --  or Escape, it changes nothing.
      Open_Helper;
      Assert_Expression ("^bild", "it starts from the expression");
      Click_Named ("regexp.expression");
      Write ("xx");
      Click_Named ("regexp.cancel");
      Assert (not Files.Model.Regexp_Helper.Is_Open (Model), "Cancel closes it");
      Open_Helper;
      Press (Guikit.Input.Key_Tab);
      Press (Guikit.Input.Key_Tab, Shift);
      Press (Guikit.Input.Key_Escape);
      Assert (not Files.Model.Regexp_Helper.Is_Open (Model), "Escape closes it");
      Files_Suite.Support.Assert_Equal (Files.Model.Filtering.Filter_Text (Model), "^bild", "the filter is as it was");
   end Test_Regexp_Helper;

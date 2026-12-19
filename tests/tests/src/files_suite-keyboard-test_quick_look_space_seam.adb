with Files.Controller;
with Files.Model.Filtering;
with Files.Model.Quick_Look;
with Files_Suite.Support.Models;
separate (Files_Suite.Keyboard)
   procedure Test_Quick_Look_Space_Seam (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      No_Mod   : Guikit.Input.Modifier_Set renames Guikit.Input.No_Modifiers;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;

      procedure Press_Space
        (Model  : in out Files.Model.Window_Model;
         Result : out Files.Interaction.Interaction_Result) is
      begin
         Files.Interaction.Handle_Key
           (Model             => Model,
            Settings          => Settings,
            Settings_Path     => "",
            Key               => Guikit.Input.Key_Space,
            Modifiers         => No_Mod,
            Result            => Result);
      end Press_Space;
   begin
      --  (1) Single selection, grid focused: Space opens Quick Look, the snapshot
      --  carries it, and the parallel space character is dropped from type-ahead.
      declare
         Model  : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Result : Files.Interaction.Interaction_Result;
      begin
         Files_Suite.Support.Models.Select_Name (Model, "Alpha.txt");
         Press_Space (Model, Result);
         Assert (Files.Model.Quick_Look.Is_Open (Model), "Space opens Quick Look for a single selection");
         Assert (Result.Clear_Pending_Text, "the grid Space shortcut drops the parallel type-ahead space");
         declare
            Snapshot : constant Files.Rendering.View_Snapshot :=
              Files.Rendering.Build_Snapshot (Model, Settings);
         begin
            Assert (Snapshot.Quick_Look.Open, "the snapshot carries the open Quick Look overlay");
         end;

         --  (2) Space again closes it.
         Press_Space (Model, Result);
         Assert (not Files.Model.Quick_Look.Is_Open (Model), "Space again closes Quick Look");

         --  (3) Reopen, then Escape closes it.
         Press_Space (Model, Result);
         Assert (Files.Model.Quick_Look.Is_Open (Model), "Space reopens Quick Look");
         Files.Interaction.Handle_Key
           (Model             => Model,
            Settings          => Settings,
            Settings_Path     => "",
            Key               => Guikit.Input.Key_Escape,
            Modifiers         => No_Mod,
            Result            => Result);
         Assert (not Files.Model.Quick_Look.Is_Open (Model), "Escape closes Quick Look");
      end;

      --  A text preview with more than its panel shows is paged with Page
      --  Up, Page Down, Home and End, within what the window measured; with
      --  nothing to page, those keys move the selection as before.
      declare
         Model  : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Result : Files.Interaction.Interaction_Result;

         procedure Press (Key : Guikit.Input.Key_Code) is
         begin
            Files.Interaction.Handle_Key
              (Model => Model, Settings => Settings, Settings_Path => "", Key => Key, Modifiers => No_Mod,
               Result => Result);
         end Press;

         function Selected_Name return String is
           (Ada.Strings.Unbounded.To_String (Files.Model.Selection.Selected_Item (Model).Name));
      begin
         Files_Suite.Support.Models.Select_Name (Model, "Alpha.txt");
         Press_Space (Model, Result);
         Files.Controller.Set_Quick_Look_Metrics (Model, Max_Scroll => 10, Page_Rows => 5);
         Press (Guikit.Input.Key_Page_Down);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Quick_Look.Scroll_Lines (Model), 4, "Page Down pages the text, a row carried over");
         Assert (Selected_Name = "Alpha.txt", "and the selection stays");
         Press (Guikit.Input.Key_End);
         Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Scroll_Lines (Model), 10, "End goes to the end");
         Press (Guikit.Input.Key_Page_Down);
         Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Scroll_Lines (Model), 10, "and no further");
         Press (Guikit.Input.Key_Page_Up);
         Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Scroll_Lines (Model), 6, "Page Up pages back");
         Press (Guikit.Input.Key_Home);
         Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Scroll_Lines (Model), 0, "Home goes to the top");

         Files.Controller.Set_Quick_Look_Metrics (Model, Max_Scroll => 0, Page_Rows => 5);
         Press (Guikit.Input.Key_End);
         Assert (Selected_Name /= "Alpha.txt",
                 "with nothing to page, End moves the selection as before");
      end;

      --  (4) No selection: Space does not open Quick Look.
      declare
         Model  : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Result : Files.Interaction.Interaction_Result;
      begin
         Files.Model.Selection.Deselect_All (Model);
         Press_Space (Model, Result);
         Assert (not Files.Model.Quick_Look.Is_Open (Model), "Space with no selection does not open Quick Look");
      end;

      --  (5) Multi-selection: Space does not open Quick Look.
      declare
         Model  : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Result : Files.Interaction.Interaction_Result;
      begin
         Files.Model.Selection.Select_All_Visible (Model);
         Assert
           (Files.Model.Selection.Selected_Count (Model) > 1, "the sample model has more than one selectable item");
         Press_Space (Model, Result);
         Assert
           (not Files.Model.Quick_Look.Is_Open (Model),
            "Space with more than one item selected does not open Quick Look");
      end;

      --  (6) Focused text field: Space types a space rather than opening Quick Look.
      declare
         Model  : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Result : Files.Interaction.Interaction_Result;
      begin
         Files_Suite.Support.Models.Select_Name (Model, "Alpha.txt");
         Files.Model.Focus_Filter_Input (Model);
         Press_Space (Model, Result);
         Assert
           (not Files.Model.Quick_Look.Is_Open (Model),
            "Space in a focused text field does not open Quick Look");
         Assert
           (not Result.Clear_Pending_Text,
            "Space in a focused field keeps its character event so it types a space");
         declare
            Typed : constant Files.Controller.Controller_Result :=
              Files.Controller.Append_Focused_Text (Model, " ");
         begin
            Files_Suite.Support.Assert_Equal
              (Typed.Status, Files.Controller.Controller_Text_Updated,
               "the space character types into the focused filter input (status)");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Filtering.Filter_Text (Model),
               " ",
               "the space character types into the focused filter input");
         end;
      end;
   end Test_Quick_Look_Space_Seam;

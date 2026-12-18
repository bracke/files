with Files.Input_Actions;
with Files.Rendering.Layouts;
with Files_Suite.Support.Models;
separate (Files_Suite.Tree)
   procedure Test_Root_Selector_Whole_Rows (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Roots    : Files.Types.String_Vectors.Vector;
      Count    : constant := 40;
      use type Files.Input_Actions.Input_Action_Kind;
      use type Files.Input_Actions.Scroll_Target;

      --  The rows on screen: each must be whole and inside the list.
      function Last_Shown return Natural is
         Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
         Layout   : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Window_W, Window_H, Line);
         Selector : constant Files.Rendering.Layouts.Root_Selector_Layout :=
           Files.Rendering.Layouts.Calculate_Root_Selector_Layout (Snapshot, Layout, Line);
         Rows     : constant Files.Rendering.Layouts.Dialogs.Root_Path_Layout_Vectors.Vector :=
           Files.Rendering.Layouts.Dialogs.Calculate_Root_Path_Layout (Snapshot, Selector);
         Last     : Natural := 0;
      begin
         Assert (not Rows.Is_Empty, "a long drive list still shows rows");
         Assert (Natural (Rows.Length) < Count, "a list longer than the view does not show every row at once");
         for Row of Rows loop
            Files_Suite.Support.Assert_Equal
              (Row.Height, Selector.Row_Height, "no row of a long drive list is cut short");
            Assert
              (Row.Y + Row.Height <= Selector.Y + Selector.Height,
               "every row of a long drive list ends inside the list");
            Last := Row.Root_Index;
         end loop;
         return Last;
      end Last_Shown;
   begin
      for Index in 1 .. Count loop
         Roots.Append (Ada.Strings.Unbounded.To_Unbounded_String ("/drive" & Index'Image));
      end loop;
      Files.Model.Root_Selector.Open (Model, Roots);
      Assert (Last_Shown < Count, "the last drive starts out of view");

      --  The wheel over the list moves the selection, which scrolls the list.
      for Step in 1 .. Count loop
         declare
            Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
            Layout   : constant Files.Rendering.Layout_Metrics :=
              Files.Rendering.Layouts.Calculate_Layout (Snapshot, Window_W, Window_H, Line);
            Selector : constant Files.Rendering.Layouts.Root_Selector_Layout :=
              Files.Rendering.Layouts.Calculate_Root_Selector_Layout (Snapshot, Layout, Line);
            Action   : constant Files.Input_Actions.Input_Action :=
              Files.Events.Translate_Scroll_At
                (Snapshot, Selector.X + Selector.Width / 2, Selector.Y + Selector.Height / 2,
                 Window_W, Window_H, Y_Offset => -1, Line_Height => Line);
         begin
            Assert
              (Action.Kind = Files.Input_Actions.Scroll_Input_Action
               and then Action.Scroll_Area = Files.Input_Actions.Scroll_Root_Selector,
               "the wheel over the drive list is the list's");
            Files.Interaction.Apply_Input_Action
              (Model, Settings, "", Action, Guikit.Input.No_Modifiers, Result);
         end;
      end loop;
      Files_Suite.Support.Assert_Equal
        (Files.Model.Root_Selector.Selected_Index (Model), Count, "the wheel reaches the last drive");
      Files_Suite.Support.Assert_Equal (Last_Shown, Count, "the last drive is scrolled into view, whole");
   end Test_Root_Selector_Whole_Rows;

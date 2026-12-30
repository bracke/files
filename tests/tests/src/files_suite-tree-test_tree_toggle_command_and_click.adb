with Guikit.Draw;
with Guikit.Layout;
with Files.Interaction.Testing;
with Files.File_System_Types;
with Files.Rendering.Layouts.Tree;
with Files.Input_Actions;
with Files.Model.Context_Menu;
with Files.Model.Tree_Panel;
with Files.Rendering.Layouts;
with Files_Suite.Support.Models;
separate (Files_Suite.Tree)
   procedure Test_Tree_Toggle_Command_And_Click (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      use type Files.Commands.Command_Id;
      use type Files.Commands.Shortcut;
      use type Files.Input_Actions.Input_Action_Kind;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;

      --  The toolbar's folder tree button: that a click on it is the toggle,
      --  and whether it is drawn switched on.
      function Button_Is_On return Boolean is
         use type Guikit.Draw.Render_Color;
         Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
         Frame    : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snapshot, Window_W, Window_H, Line);
         Toolbar  : constant Guikit.Layout.Toolbar_Layout :=
           Guikit.Layout.Calculate_Toolbar_Layout (Window_W, Line);
         X        : constant Natural :=
           Guikit.Layout.Toolbar_Left_Button_X (Toolbar, 1) + Guikit.Layout.Toolbar_Left_Button_Width (Toolbar, 1) / 2;
         Y        : constant Natural :=
           Files.Rendering.Layouts.Toolbar_Box_Y
             (Files.Rendering.Layouts.Toolbar_Y
                (Files.Rendering.Layouts.Calculate_Layout (Snapshot, Window_W, Window_H, Line)), Line)
           + Guikit.Layout.Toolbar_Input_Height (Line) / 2;
         Action   : constant Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Click (Snapshot, Frame, X, Y, Window_W, Window_H, Line_Height => Line);
      begin
         Assert (Action.Kind = Files.Input_Actions.Command_Input_Action
                 and then Action.Command = Files.Commands.Toggle_Folder_Tree_Command,
                 "the button beside the drive selector's toggles the tree");
         return
           (for some Rect of Frame.Rectangles =>
              Rect.Color = Guikit.Draw.Selection_Color
              and then X in Rect.X .. Rect.X + Rect.Width - 1
              and then Y in Rect.Y .. Rect.Y + Rect.Height - 1);
      end Button_Is_On;
   begin
      Assert (not Button_Is_On, "the tree's button is off while the tree is closed");
      Assert (Files.Commands.Shortcut_For (Files.Commands.Toggle_Folder_Tree_Command)
              = (Present => True, Key => Guikit.Input.Key_F9, others => <>),
              "F9 toggles the tree");
      Files.Interaction.Testing.Execute_Command
        (Model, Settings, "", Files.Commands.Toggle_Folder_Tree_Command,
         Guikit.Input.No_Modifiers, Result);
      Assert (Files.Model.Tree_Panel.Is_Open (Model), "the toggle command opens the folder tree");
      Assert (Button_Is_On, "and its button is on while it is open");
      Assert (Files.Model.Tree_Panel.Node_Count (Model) > 0, "opening the tree seeds it with root nodes");

      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Frame    : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snapshot, Window_W, Window_H, Line);
         Layout   : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Window_W, Window_H, Line);
         Panel    : constant Files.Rendering.Layouts.Tree_Panel_Layout :=
           Files.Rendering.Layouts.Calculate_Tree_Panel_Layout (Snapshot, Layout, Line);
         Rows     : constant Files.Rendering.Layouts.Tree.Tree_Row_Layout_Vectors.Vector :=
           Files.Rendering.Layouts.Tree.Calculate_Tree_Row_Layout (Snapshot, Panel, Line);
         Target   : constant String := Files.Model.Tree_Panel.Node_Path (Model, 1);
         Expected : constant Files.File_System_Types.Path_Result :=
           Files.File_System.Normalize_Path (Target);
         Action   : Files.Input_Actions.Input_Action;
         X, Y     : Natural := 0;
      begin
         Assert (not Rows.Is_Empty, "the open tree lays out at least one row");
         declare
            Row : constant Files.Rendering.Layouts.Tree.Tree_Row_Layout := Rows.Element (1);
         begin
            X := Row.Triangle_X + Line + 2;
            Y := Row.Y + Row.Height / 2;
         end;
         Action :=
           Files.Events.Translate_Click
             (Snapshot, Frame, X, Y, Window_W, Window_H, Line_Height => Line);
         Files_Suite.Support.Assert_Equal
           (Action.Kind,
            Files.Input_Actions.Tree_Click_Input_Action,
            "a tree label coordinate translates to a tree click");
         Assert (not Action.Expander, "clicking the label navigates rather than toggles");

         --  A tree action queued before another overlay opens must not navigate
         --  through that top-most surface.
         Files.Model.Context_Menu.Open
           (Model, X, Y, Files.UI_Types.Context_Menu_Empty);
         declare
            Path_Before : constant String := Files.Model.Current_Path (Model);
            Revision    : constant Natural := Files.Model.Revision (Model);
         begin
            Files.Interaction.Apply_Input_Action
              (Model, Settings, "", Action,
               Guikit.Input.No_Modifiers, Result);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Current_Path (Model), Path_Before,
               "a delayed tree-row click is contained by the context menu (path)");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Revision (Model), Revision,
               "a delayed tree-row click is contained by the context menu (revision)");
            Assert
              (Files.Model.Context_Menu.Is_Open (Model),
               "a delayed tree-row click is contained by the context menu (menu open)");
            Files_Suite.Support.Assert_Equal
              (Result.Status, Files.Controller.Controller_Ignored,
               "a delayed tree-row click is contained by the context menu (status)");
         end;
         Files.Model.Context_Menu.Close (Model);

         Files.Interaction.Apply_Input_Action
           (Model, Settings, "", Action, Guikit.Input.No_Modifiers, Result);
         Assert
           (Expected.Status = Files.File_System_Types.Path_Valid
              and then Files.Model.Current_Path (Model) = To_String (Expected.Directory_Path),
            "clicking a tree label navigates to that directory; node 1 was """
            & Target & """, which normalized to """
            & To_String (Expected.Directory_Path) & """, and we landed on """
            & Files.Model.Current_Path (Model) & """");
      end;

      Files.Interaction.Testing.Execute_Command
        (Model, Settings, "", Files.Commands.Toggle_Folder_Tree_Command,
         Guikit.Input.No_Modifiers, Result);
      Assert (not Files.Model.Tree_Panel.Is_Open (Model), "toggling again closes the folder tree");
   end Test_Tree_Toggle_Command_And_Click;

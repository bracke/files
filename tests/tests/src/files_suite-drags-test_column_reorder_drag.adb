with Files.Item_Lists;
with Files.Preference_Types;
with Files.Input_Actions;
with Files.Rendering.Layouts;
with Files_Suite.Support.Disk;
with Files.Text_Basics;

separate (Files_Suite.Drags)
   procedure Test_Column_Reorder_Drag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Preference_Types.Detail_Column;
      use type Files.Preference_Types.Detail_Column_Order;
      use type Files.Types.Sort_Field;

      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Items    : Files.Items.Item_Vectors.Vector;
      Model    : Files.Model.Window_Model;
   begin
      for Index in 1 .. 8 loop
         Items.Append
           (Files.Item_Lists.Make_Item
              (Files_Suite.Support.Disk.Root, "item-" & Files.Text_Basics.Natural_Text (Index),
               Files.Types.Regular_File_Item, "text/plain"));
      end loop;
      Files.Model.Initialize
        (Model, Files_Suite.Support.Disk.Root, Items, Files_Suite.Support.Disk.Root,
         Default_View_Mode => Files.Preference_Types.Details);

      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Frame    : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snapshot, Window_W, Window_H, Line);
         Layout   : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Window_W, Window_H, Line);
         Rows     : constant Files.Rendering.Layouts.Item_Layout_Vectors.Vector :=
           Files.Rendering.Layouts.Calculate_Item_Layout (Snapshot, Layout, Line);
         Row      : Files.Rendering.Layouts.Item_Layout;
         Found    : Boolean := False;
         Header_Y : Natural;
         Cell_X   : Natural;
         Drop_X   : Natural;
         Action   : Files.Input_Actions.Input_Action;
         Drop     : Natural;
      begin
         for Cell of Rows loop
            if Cell.Visible_Index = 1 then
               Row := Cell;
               Found := True;
               exit;
            end if;
         end loop;
         Assert (Found, "the details list lays out a first data row");
         Header_Y := (Layout.Main_Y + Row.Y) / 2;
         Cell_X   := Row.Size_X + Row.Size_Width / 2;
         Drop_X   := Row.Modified_X + Row.Modified_Width / 2;

         --  A press on the size column's cell body (clear of any separator)
         --  begins a reorder drag carrying the dragged column and its sort
         --  command, rather than immediately sorting.
         Action :=
           Files.Events.Translate_Click
             (Snapshot, Frame, Cell_X, Header_Y, Window_W, Window_H, Line_Height => Line);
         Files_Suite.Support.Assert_Equal
           (Action.Kind,
            Files.Input_Actions.Column_Reorder_Begin_Input_Action,
            "a press on a header cell body begins a column reorder");
         Files_Suite.Support.Assert_Equal
           (Action.Column,
            Files.Preference_Types.Size_Column,
            "the reorder targets the column whose cell body was pressed");
         Files_Suite.Support.Assert_Equal
           (Action.Sort_Command,
            Files.Commands.Sort_By_Size_Command,
            "the reorder-begin action carries the column's sort command for the click fallback");

         --  Dropping the dragged column over the modified column moves it there
         --  and persists the new order.
         Drop :=
           Files.Rendering.Hit.Details_Header_Drop_Index
             (Snapshot, Layout, Drop_X, Header_Y, Line_Height => Line);
         Assert (Drop in Files.Preference_Types.Detail_Column_Index,
                 "the drop coordinate resolves to a valid target slot");

         --  While the size column is dragged over the modified column, the
         --  header tints the dragged cell and draws the drop bar: two more
         --  rectangles than the same hover without a drag.
         declare
            Hover    : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands
                (Snapshot, Window_W, Window_H, Line,
                 Pointer => (Hover_X => Drop_X, Hover_Y => Header_Y, Has_Hover => True, others => <>));
            Dragging : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands
                (Snapshot, Window_W, Window_H, Line,
                 Pointer => (Hover_X => Drop_X, Hover_Y => Header_Y, Has_Hover => True,
                             Reordering => True, Reorder_Column => Files.Preference_Types.Size_Column,
                             others => <>));
            Still    : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands
                (Snapshot, Window_W, Window_H, Line,
                 Pointer => (Hover_X => Cell_X, Hover_Y => Header_Y, Has_Hover => True,
                             Reordering => True, Reorder_Column => Files.Preference_Types.Size_Column,
                             others => <>));
         begin
            Files_Suite.Support.Assert_Equal
              (Natural (Dragging.Rectangles.Length),
               Natural (Hover.Rectangles.Length) + 2,
               "a column dragged over another shows its tint and the drop bar");
            Files_Suite.Support.Assert_Equal
              (Natural (Still.Rectangles.Length),
               Natural (Hover.Rectangles.Length) + 1,
               "a column dragged over its own place shows its tint but no drop bar");
         end;
         Files.Interaction.Apply_Column_Reorder
           (Model, Settings, "", Files.Preference_Types.Size_Column, Drop, Result);
         Assert (Result.Settings_Changed, "the reorder drop reports a persisted change");
         Files_Suite.Support.Assert_Equal
           (Settings.Column_Order (2),
            Files.Preference_Types.Size_Column,
            "the dropped column takes the target slot in the persisted order");
      end;

      --  A press/release with no movement still sorts: applying the sort command
      --  the reorder-begin action carried changes the sort field and leaves the
      --  column order untouched.
      declare
         Fresh    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Order_Before : constant Files.Preference_Types.Detail_Column_Order := Fresh.Column_Order;
         Sort_Before  : constant Files.Types.Sort_Field := Files.Model.Sort_Field_Of (Model);
         Sort_Action  : constant Files.Input_Actions.Input_Action :=
           (Kind    => Files.Input_Actions.Command_Input_Action,
            Command => Files.Commands.Sort_By_Size_Command);
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Fresh, "", Sort_Action, Guikit.Input.No_Modifiers, Result);
         Assert (Files.Model.Sort_Field_Of (Model) /= Sort_Before,
                 "a click without a drag applies the sort command");
         Assert (Fresh.Column_Order = Order_Before,
                 "a sort click leaves the column order unchanged");
      end;

      --  A press on a header separator still begins a resize, never a reorder.
      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Frame    : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snapshot, Window_W, Window_H, Line);
         Layout   : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Window_W, Window_H, Line);
         Rows     : constant Files.Rendering.Layouts.Item_Layout_Vectors.Vector :=
           Files.Rendering.Layouts.Calculate_Item_Layout (Snapshot, Layout, Line);
         Row      : Files.Rendering.Layouts.Item_Layout;
         Found    : Boolean := False;
         Action   : Files.Input_Actions.Input_Action;
      begin
         for Cell of Rows loop
            if Cell.Visible_Index = 1 then
               Row := Cell;
               Found := True;
               exit;
            end if;
         end loop;
         Assert (Found, "the reordered details list lays out a first data row");
         Action :=
           Files.Events.Translate_Click
             (Snapshot, Frame, Row.Size_X, (Layout.Main_Y + Row.Y) / 2,
              Window_W, Window_H, Line_Height => Line);
         Files_Suite.Support.Assert_Equal
           (Action.Kind,
            Files.Input_Actions.Column_Resize_Begin_Input_Action,
            "a separator press still begins a resize, not a reorder");
      end;
   end Test_Column_Reorder_Drag;

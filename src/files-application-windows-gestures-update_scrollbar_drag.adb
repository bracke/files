with Files.Controller;
with Files.Input_Actions;
with Files.Rendering.Layouts;
separate (Files.Application.Windows.Gestures)
   procedure Update_Scrollbar_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is
      Window_W : Glfw.Size renames Geometry.Window_W;
      Window_H : Glfw.Size renames Geometry.Window_H;
      Frame_W  : Glfw.Size renames Geometry.Frame_W;
      Frame_H  : Glfw.Size renames Geometry.Frame_H;
      use type Files.Input_Actions.Scroll_Target;

      procedure Cancel_Drag is
      begin
         Runtime.Scrollbar_Drag_Target := Files.Input_Actions.No_Scroll_Target;
         Runtime.Scrollbar_Drag_Anchor := 0;
      end Cancel_Drag;
   begin
      if Runtime.Scrollbar_Drag_Target = Files.Input_Actions.No_Scroll_Target then
         return;
      elsif not Mouse_Down
        or else Window_W = 0 or else Window_H = 0
        or else Frame_W = 0 or else Frame_H = 0
      then
         Cancel_Drag;
         return;
      end if;

      Refresh_Snapshot (Runtime);
      declare
         Y_Frame      : constant Natural := Window_Policy.Scale_Coordinate (Cursor_Y, Window_H, Frame_H);
         Line_Height  : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
         Snapshot     : Files.Rendering.View_Snapshot renames Runtime.View.Snapshots (Runtime.View.Current_Slot);
         Layout       : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout
             (Snapshot, Natural (Frame_W), Natural (Frame_H), Line_Height);

         --  Place Target where the thumb is dragged to: Track_Y and
         --  Track_H are its track, Thumb_H the thumb, Maximum the region's
         --  furthest position. A region showing no scrollbar (it fits) or
         --  with nowhere to go ends the drag.
         procedure Drag
           (Target  : Files.Input_Actions.Scroll_Target;
            Visible : Boolean;
            Track_Y : Natural;
            Track_H : Natural;
            Thumb_H : Natural;
            Maximum : Natural)
         is
            --  Scroll_Drag_Anchor is a packed event payload. Use a wider type
            --  for the subtraction so even a malformed extreme value is
            --  clamped instead of overflowing before validation can contain it.
            Drag_Range : constant Long_Long_Integer :=
              Long_Long_Integer'Max
                (0, Long_Long_Integer (Track_H) - Long_Long_Integer (Thumb_H));
            Wanted_Top : constant Long_Long_Integer :=
              Long_Long_Integer (Y_Frame)
              - Long_Long_Integer (Runtime.Scrollbar_Drag_Anchor);
            Rel_Y      : constant Long_Long_Integer :=
              Long_Long_Integer'Min (Drag_Range, Long_Long_Integer'Max (0, Wanted_Top - Long_Long_Integer (Track_Y)));
         begin
            if not Visible or else Drag_Range <= 0 or else Maximum = 0 then
               Cancel_Drag;
               return;
            end if;
            Files.Controller.Scroll_To
              (Runtime.Model, Target,
               Files.Application.Window_Policy.Scrollbar_Drag_Offset
                 (Thumb_Top    => Natural (Rel_Y),
                  Track_Length => Track_H,
                  Thumb_Length => Thumb_H,
                  Maximum      => Maximum));
         end Drag;

         procedure Drag_Main_View is
            Main_View : constant Files.Rendering.Layouts.Main_View_Layout :=
              Files.Rendering.Layouts.Calculate_Main_View_Layout (Snapshot, Layout, Line_Height);
         begin
            Drag (Files.Input_Actions.Scroll_Main_View,
                  Visible => Main_View.Scrollbar_Visible,
                  Track_Y => Main_View.Scrollbar_Y,
                  Track_H => Main_View.Scrollbar_Track_Height,
                  Thumb_H => Main_View.Scrollbar_Height,
                  Maximum => Files.Rendering.Layouts.Main_View_Max_Scroll (Main_View, Line_Height));
         end Drag_Main_View;

         procedure Drag_Info_Pane is
            Info_Pane : constant Files.Rendering.Layouts.Info_Pane_Layout :=
              Files.Rendering.Layouts.Calculate_Info_Pane_Layout (Snapshot, Layout, Line_Height);
         begin
            Drag (Files.Input_Actions.Scroll_Info_Pane,
                  Visible => Info_Pane.Scrollbar_Visible,
                  Track_Y => Info_Pane.Scrollbar_Y,
                  Track_H => Info_Pane.Scrollbar_Track_Height,
                  Thumb_H => Info_Pane.Scrollbar_Height,
                  Maximum => Files.Rendering.Layouts.Info_Pane_Max_Scroll (Info_Pane, Line_Height));
         end Drag_Info_Pane;

         procedure Drag_Tree_Panel is
            Tree_Panel : constant Files.Rendering.Layouts.Tree_Panel_Layout :=
              Files.Rendering.Layouts.Calculate_Tree_Panel_Layout (Snapshot, Layout, Line_Height);
         begin
            Drag (Files.Input_Actions.Scroll_Tree_Panel,
                  Visible => Tree_Panel.Scrollbar_Visible and then Tree_Panel.Row_Height > 0,
                  Track_Y => Tree_Panel.Scrollbar_Y,
                  Track_H => Tree_Panel.Scrollbar_Track_Height,
                  Thumb_H => Tree_Panel.Scrollbar_Height,
                  Maximum => Files.Rendering.Layouts.Tree_Max_Scroll (Snapshot, Tree_Panel));
         end Drag_Tree_Panel;
      begin
         case Runtime.Scrollbar_Drag_Target is
            when Files.Input_Actions.Scroll_Main_View  => Drag_Main_View;
            when Files.Input_Actions.Scroll_Info_Pane  => Drag_Info_Pane;
            when Files.Input_Actions.Scroll_Tree_Panel => Drag_Tree_Panel;
            when others                                => Cancel_Drag;
         end case;
      end;
   end Update_Scrollbar_Drag;

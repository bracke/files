with Files.Model.Playback;
with Files.Model.Quick_Look;
with Files.Input_Actions;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Layouts.Tabs;
separate (Files.Application.Windows)
   procedure Handle_Scroll_Input
     (Runtime : in out Runtime_Window)
   is
      Action : Files.Input_Actions.Input_Action;
      Offset : Integer;
      Geometry : Window_Geometry;
      Window_W : Glfw.Size renames Geometry.Window_W;
      Window_H : Glfw.Size renames Geometry.Window_H;
      Frame_W  : Glfw.Size renames Geometry.Frame_W;
      Frame_H  : Glfw.Size renames Geometry.Frame_H;
      Cursor_X : Glfw.Input.Mouse.Coordinate := 0.0;
      Cursor_Y : Glfw.Input.Mouse.Coordinate := 0.0;

      --  Zoom the preview, what is under the pointer staying there.
      procedure Zoom_At_Pointer (Steps : Integer) is
         Line : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
      begin
         Geometry := Geometry_Of (Runtime);
         Gestures.Read_Cursor (Runtime, Cursor_X, Cursor_Y);
         Refresh_Snapshot (Runtime);
         declare
            Panel : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
              Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
                (Files.Rendering.Layouts.Calculate_Layout
                   (Runtime.View.Snapshots (Runtime.View.Current_Slot), Natural (Frame_W), Natural (Frame_H), Line),
                 Line, Whole => Files.Model.Quick_Look.Is_Window (Runtime.Model),
             Sound => Files.Model.Playback.Is_Shown (Runtime.Model));
         begin
            Files.Controller.Zoom_Preview
              (Runtime.Model, Steps,
               Held => Files.Application.Window_Policy.Cursor_Is_Inside_Window
                         (Cursor_X, Cursor_Y, Window_W, Window_H),
               At_X => Files.Rendering.Layouts.Dialogs.Preview_Column
                         (Panel, Files.Application.Window_Policy.Scale_X (Cursor_X, Window_W, Frame_W)),
               At_Y => Window_Policy.Scale_Coordinate (Cursor_Y, Window_H, Frame_H) - Panel.Content_Y);
         end;
      end Zoom_At_Pointer;
   begin
      if Runtime.Handle = null or else Runtime.Handle.Pending_Scroll = 0 then
         return;
      end if;

      Offset := Runtime.Handle.Pending_Scroll;
      Runtime.Handle.Pending_Scroll := 0;

      --  Ctrl + scroll: live font-size adjustment (zoom in / out).
      declare
         Modifiers : constant Guikit.Input.Modifier_Set :=
           To_Modifiers (As_Window (Runtime.Handle));
      begin
         --  Over an open preview Ctrl with the wheel zooms the preview, and
         --  the wheel alone moves a zoomed image (with Shift, sideways) and
         --  goes on through a document's pages.
         if Files.Model.Quick_Look.Is_Open (Runtime.Model)
           and then (Modifiers (Guikit.Input.Control_Key) or else Files.Model.Quick_Look.Zoomed_In (Runtime.Model)
                    or else Files.Model.Quick_Look.Shows_Pages (Runtime.Model))
         then
            declare
               Steps : constant Integer := Window_Policy.Add_Pending_Scroll (0, Offset);
            begin
               if Modifiers (Guikit.Input.Control_Key) then
                  Zoom_At_Pointer (Steps);
               elsif Modifiers (Guikit.Input.Shift_Key) then
                  Files.Controller.Pan_Preview (Runtime.Model, Right => -Steps, Down => 0);
               else
                  Files.Controller.Pan_Preview (Runtime.Model, Right => 0, Down => -Steps);
               end if;
            end;
            return;
         end if;
         if Modifiers (Guikit.Input.Control_Key) then
            --  Ctrl+wheel is always the icon zoom's, never a scroll, as in a
            --  file manager: the shown view's icons grow or shrink, the text
            --  keeps its size (the settings window sizes that). An overlay
            --  that owns input keeps it from zooming (Apply_Icon_Zoom).
            declare
               Zoomed : Files.Interaction.Interaction_Result;
            begin
               --  In force now, its save deferred and written once the
               --  wheel rests (Save_Held_Settings).
               Files.Interaction.Apply_Icon_Zoom
                 (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path),
                  Window_Policy.Add_Pending_Scroll (0, Offset), Save_Now => False, Result => Zoomed);
               if Zoomed.Settings_Changed then
                  Runtime.Held_At := Ada.Real_Time.Clock;
               end if;
            end;
            return;
         end if;
      end;

      Geometry := Geometry_Of (Runtime);
      Gestures.Read_Cursor (Runtime, Cursor_X, Cursor_Y);
      if Runtime.Split then
         --  The wheel over the other pane makes it the active one.
         if Panes.Under_Other (Runtime, Cursor_X) then
            Panes.Switch (Runtime);
            Geometry := Geometry_Of (Runtime);
         end if;
         Cursor_X := Cursor_X - Panes.Window_X (Runtime);
      end if;

      if Window_W = 0 or else Window_H = 0 or else Frame_W = 0 or else Frame_H = 0 then
         --  Without viewport geometry there is no meaningful scroll target or
         --  maximum offset. Discard the event instead of accumulating invisible
         --  main/info offsets while the window is minimized.
         Action := (Kind => Files.Input_Actions.No_Input_Action);
      elsif not Files.Application.Window_Policy.Cursor_Is_Inside_Window (Cursor_X, Cursor_Y, Window_W, Window_H) then
         Action := (Kind => Files.Input_Actions.No_Input_Action);
      else
         declare
            X        : constant Natural := Files.Application.Window_Policy.Scale_X (Cursor_X, Window_W, Frame_W);
            Y        : constant Natural := Window_Policy.Scale_Coordinate (Cursor_Y, Window_H, Frame_H);
            --  The pane under the pointer is the one drawn there, as for a
            --  click (Hit_Slot), not the model as a change since has laid it
            --  out.
            Snapshot : Files.Rendering.View_Snapshot renames Runtime.View.Snapshots (Hit_Slot (Runtime));
            Top      : Files.Model.Input_Overlay;
            use type Files.Rendering.Layouts.Tabs.Tab_Part;
         begin
            --  Over the tab bar it scrolls the tabs, up towards the first.
            if not Files.Model.Topmost_Overlay (Runtime.Model, Top)
              and then Gestures.Tab_Bar_Hit (Runtime, Geometry, X, Y).Part /= Files.Rendering.Layouts.Tabs.No_Part
            then
               Gestures.Scroll_Tab_Bar (Runtime, -Window_Policy.Add_Pending_Scroll (0, Offset));
               return;
            end if;
            Action :=
              Files.Events.Translate_Scroll_At
                (Snapshot    => Snapshot,
                 X           => X,
                 Y           => Y,
                 Width       => Natural (Frame_W),
                 Height      => Natural (Frame_H),
                 Y_Offset    => Offset,
                 Line_Height => Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size));
         end;
      end if;

      --  Dispatched like every other input, so the scroll gets the same
      --  follow-ups.
      if Action.Kind = Files.Input_Actions.Scroll_Input_Action then
         Dispatch_Click_Action (Runtime, Action, To_Modifiers (As_Window (Runtime.Handle)));
      end if;
   end Handle_Scroll_Input;

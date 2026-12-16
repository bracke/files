with Files.Controller;
with Files.Input_Actions;
with Files.Model.Selection;
with Files.Rendering.Layouts;
separate (Files.Application.Windows.Gestures)
   procedure Update_Marquee_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is
      Window_W : Glfw.Size renames Geometry.Window_W;
      Window_H : Glfw.Size renames Geometry.Window_H;
      Frame_W  : Glfw.Size renames Geometry.Frame_W;
      Frame_H  : Glfw.Size renames Geometry.Frame_H;
      X_Frame : Integer;
      Y_Frame : Integer;

      --  The origin is a screen point on content that scrolls: shift it by
      --  however far the rows moved since it was last placed (a wheel turn,
      --  the auto-scroll below, measured in pixels as the renderer may snap
      --  to a row period), so it stays on the row the press was on.
      procedure Follow_Scroll (Main_View : Files.Rendering.Layouts.Main_View_Layout) is
      begin
         Runtime.Marquee.Origin_Y :=
           Files.Rendering.Layouts.Follow_Marquee_Origin
             (Runtime.Marquee.Origin_Y, Runtime.Marquee.Scroll_Pixels, Main_View.Scroll_Pixels);
         Runtime.Marquee.Scroll_Pixels := Main_View.Scroll_Pixels;
      end Follow_Scroll;

      --  Auto-scroll: while the cursor is dragged to (or past) the top or
      --  bottom of the scrollable rows area, scroll the list so items beyond
      --  the current view can be rubber-banded in one gesture; the origin
      --  follows the scroll, so items already inside the band stay in it as
      --  they move off screen.
      procedure Auto_Scroll
        (Layout      : in out Files.Rendering.Layout_Metrics;
         Main_View   : in out Files.Rendering.Layouts.Main_View_Layout;
         Line_Height : Positive)
      is
         Max_Lines  : constant Natural := Files.Rendering.Layouts.Main_View_Max_Scroll (Main_View, Line_Height);
         Current    : constant Natural := Files.Model.Main_View_Scroll_Lines (Runtime.Model);
         Step       : constant Integer :=
           Files.Rendering.Layouts.Marquee_Auto_Scroll_Step
             (Cursor_Y      => Y_Frame,
              Region_Top    => Integer (Main_View.Scrollbar_Y),
              Region_Bottom =>
                Integer (Main_View.Scrollbar_Y) + Integer (Main_View.Scrollbar_Track_Height),
              Line_Height   => Line_Height);
      begin
         if Step /= 0 then
            declare
               New_Lines : constant Natural := Files.Rendering.Layouts.Auto_Scrolled_Lines (Current, Step, Max_Lines);
            begin
               if New_Lines /= Current then
                  Runtime.Marquee.Auto_Scrolled := True;
                  Files.Controller.Scroll_To (Runtime.Model, Files.Input_Actions.Scroll_Main_View, New_Lines);
                  Refresh_Snapshot (Runtime);
                  Layout := Files.Rendering.Layouts.Calculate_Layout
                    (Runtime.View.Snapshots (Runtime.View.Current_Slot), Natural (Frame_W), Natural (Frame_H),
                     Line_Height);
                  Main_View :=
                    Files.Rendering.Layouts.Calculate_Main_View_Layout
                      (Runtime.View.Snapshots (Runtime.View.Current_Slot), Layout, Line_Height);
                  Follow_Scroll (Main_View);
               end if;
            end;
         end if;
      end Auto_Scroll;

      --  Selects what the band covers, hit-tested in unscrolled content
      --  coordinates, and records the band to draw.
      procedure Select_Band
        (Layout      : Files.Rendering.Layout_Metrics;
         Main_View   : Files.Rendering.Layouts.Main_View_Layout;
         Line_Height : Positive)
      is
         Band : constant Files.Rendering.Layouts.Marquee_Band :=
           Files.Rendering.Layouts.Marquee_Band_Of
             (Runtime.Marquee.Origin_X, Runtime.Marquee.Origin_Y, X_Frame, Y_Frame, Main_View.Scroll_Pixels);
         Band_X : Natural renames Band.Content_X;
         Band_Y : Natural renames Band.Content_Y;
         Band_W : Natural renames Band.Content_Width;
         Band_H : Natural renames Band.Content_Height;
      begin
         declare
            --  Hit-tested in unscrolled content coordinates: a row the
            --  auto-scroll moved off screen has no area on screen but is
            --  still inside the band. Only the band's rows are laid out.
            Items : constant Files.Rendering.Layouts.Placed_Item_Layout :=
              Files.Rendering.Layouts.Place_Item_Layout
                (Runtime.View.Snapshots (Runtime.View.Current_Slot), Layout, Line_Height,
                 Whole_Content => True, Window_Top => Band_Y, Window_Height => Natural'Max (Band_H, 1));
         begin
            --  The base's rows, again only when the rows may have moved.
            if Runtime.Marquee.Additive then
               declare
                  Key : constant Natural := Files.Model.Selection.Visible_Rows_Key (Runtime.Model);
               begin
                  if not Runtime.Marquee.Base_Rows_Known or else Runtime.Marquee.Base_Rows_Key /= Key then
                     Runtime.Marquee.Base_Rows :=
                       Files.Interaction.Marquee_Base_Rows (Runtime.Model, Runtime.Marquee.Base);
                     Runtime.Marquee.Base_Rows_Key := Key;
                     Runtime.Marquee.Base_Rows_Known := True;
                  end if;
               end;
            end if;
            Files.Interaction.Apply_Marquee_Selection
              (Model     => Runtime.Model,
               Hits      =>
                 Files.Rendering.Hit.Items_In_Rect (Items, Band_X, Band_Y, Band_W, Band_H),
               Additive  => Runtime.Marquee.Additive,
               Base_Rows => Runtime.Marquee.Base_Rows);
         end;
         Runtime.Marquee.Rect_X := Band.Screen_X;
         Runtime.Marquee.Rect_Y := Band.Screen_Y;
         Runtime.Marquee.Rect_W := Band.Screen_Width;
         Runtime.Marquee.Rect_H := Band.Screen_Height;
         Runtime.Marquee.Last_X := X_Frame;
         Runtime.Marquee.Last_Y := Y_Frame;
         Runtime.Marquee.Last_Scroll := Files.Model.Main_View_Scroll_Lines (Runtime.Model);
      end Select_Band;

   begin
      if not Runtime.Marquee.Active then
         return;
      elsif Window_W = 0 or else Window_H = 0 or else Frame_W = 0 or else Frame_H = 0 then
         Runtime.Marquee.Active := False;
         return;
      end if;

      X_Frame := Files.Application.Window_Policy.Scale_X (Cursor_X, Window_W, Frame_W);
      Y_Frame := Files.Application.Window_Policy.Scale_Coordinate (Cursor_Y, Window_H, Frame_H);

      if not Mouse_Down then
         --  Released: end the gesture and stop drawing the rectangle, keeping
         --  whatever selection the drag produced. A plain click on empty space
         --  that never crossed the threshold clears the selection, as a click
         --  beside the files does elsewhere; with Ctrl or Shift held it keeps it.
         Runtime.Marquee.Active := False;
         Runtime.Marquee.Rect_W := 0;
         Runtime.Marquee.Rect_H := 0;
         if Files.Application.Window_Policy.Empty_Click_Clears (Runtime.Marquee.Moved, Runtime.Marquee.Additive) then
            Dispatch_Click_Action
              (Runtime,
               (Kind    => Files.Input_Actions.Command_Input_Action,
                Command => Files.Commands.Deselect_All_Command),
               Guikit.Input.No_Modifiers);
         end if;
         return;
      end if;

      if not Runtime.Marquee.Moved then
         --  Frame pixels: the drag distance is scaled to them.
         if Files.Application.Window_Policy.Is_Drag
           (Long_Float (X_Frame - Runtime.Marquee.Origin_X), Long_Float (Y_Frame - Runtime.Marquee.Origin_Y),
            Runtime.Pixel_Ratio)
         then
            Runtime.Marquee.Moved := True;
         else
            return;
         end if;
      end if;

      --  Held still, with no scroll since the last pass: the band and its
      --  selection are what they were, so the items are not laid out again
      --  (which, every pass of a held button, would keep a core busy).
      if X_Frame = Runtime.Marquee.Last_X
        and then Y_Frame = Runtime.Marquee.Last_Y
        and then Files.Model.Main_View_Scroll_Lines (Runtime.Model) = Runtime.Marquee.Last_Scroll
        and then not Runtime.Marquee.Auto_Scrolled
      then
         return;
      end if;
      Runtime.Marquee.Auto_Scrolled := False;

      --  The selection this drag move sets bumps the model revision, so the
      --  render that follows rebuilds the snapshot once; laying out here reuses
      --  the current one (normally the frame just drawn).
      Refresh_Snapshot (Runtime);
      declare
         Line_Height : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);

         Layout    : Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout
             (Runtime.View.Snapshots (Runtime.View.Current_Slot), Natural (Frame_W), Natural (Frame_H), Line_Height);
         Main_View : Files.Rendering.Layouts.Main_View_Layout :=
           Files.Rendering.Layouts.Calculate_Main_View_Layout
             (Runtime.View.Snapshots (Runtime.View.Current_Slot), Layout, Line_Height);
      begin
         Follow_Scroll (Main_View);
         --  Nothing to auto-scroll when it all fits (no bar).
         if Main_View.Scrollbar_Visible then
            Auto_Scroll (Layout, Main_View, Line_Height);
         end if;
         Select_Band (Layout, Main_View, Line_Height);
      end;
   end Update_Marquee_Drag;

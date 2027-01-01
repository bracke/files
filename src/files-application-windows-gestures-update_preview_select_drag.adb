with Files.Model.Playback;
with Files.Model.Quick_Look;
with Files.Rendering.Layouts.Dialogs;
separate (Files.Application.Windows.Gestures)
   procedure Update_Preview_Select_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is
      use type Ada.Real_Time.Time;
      package Dialogs renames Files.Rendering.Layouts.Dialogs;

      --  From one step of the scroll past an edge to the next, and its rows
      --  at most.
      Scroll_Pace : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (50);
      Most_Rows   : constant := 3;

      X, Y : Natural;
      Line : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
      Now  : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;

      function Look return Files.Rendering.Quick_Look_Snapshot is
        (Runtime.View.Snapshots (Runtime.View.Current_Slot).Quick_Look);

      --  A text's scroll in rows, a page's in pixels.
      function Scrolled return Natural is
        (if Files.Model.Quick_Look.Shows_Pages (Runtime.Model) then Files.Model.Quick_Look.Scroll_Y (Runtime.Model)
         else Files.Model.Quick_Look.Scroll_Lines (Runtime.Model));
   begin
      if not Runtime.Preview_Select then
         return;
      elsif not Mouse_Down or else Geometry.Window_W = 0 or else Geometry.Window_H = 0
        or else Geometry.Frame_W = 0 or else Geometry.Frame_H = 0
        or else not Files.Model.Quick_Look.Is_Open (Runtime.Model)
        or else To_String (Runtime.Preview_Select_Path) /= Files.Model.Quick_Look.Path (Runtime.Model)
      then
         Runtime.Preview_Select := False;
         return;
      end if;

      X := Files.Application.Window_Policy.Scale_X (Cursor_X, Geometry.Window_W, Geometry.Frame_W);
      Y := Files.Application.Window_Policy.Scale_Coordinate (Cursor_Y, Geometry.Window_H, Geometry.Frame_H);
      if Runtime.Preview_Select_Scroll = Natural'Last then
         Runtime.Preview_Select_Scroll := Scrolled;
      end if;

      Refresh_Snapshot (Runtime);
      declare
         Layout : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout
             (Runtime.View.Snapshots (Runtime.View.Current_Slot), Natural (Geometry.Frame_W),
              Natural (Geometry.Frame_H), Line);
         Panel  : constant Dialogs.Quick_Look_Layout := Dialogs.Calculate_Quick_Look_Layout
            (Layout, Line, Whole => Files.Model.Quick_Look.Is_Window (Runtime.Model),
             Sound => Files.Model.Playback.Is_Shown (Runtime.Model));
         --  Only past the text's own edges, not in its first or last row.
         Step   : constant Integer :=
           Files.Rendering.Layouts.Marquee_Auto_Scroll_Step
             (Cursor_Y      => Y,
              Region_Top    => Panel.Content_Y - Line,
              Region_Bottom => Panel.Content_Y + Panel.Content_Height + Line,
              Line_Height   => Line,
              Max_Step      => Most_Rows);
         Result : Files.Interaction.Interaction_Result;
      begin
         if Step /= 0 and then Now >= Runtime.Preview_Scroll_At then
            declare
               Bar : constant Dialogs.Preview_Bar := Dialogs.Calculate_Preview_Bars (Look, Panel, Layout, Line).Down;
            begin
               Runtime.Preview_Scroll_At := Now + Scroll_Pace;
               if Bar.Visible then
                  Files.Controller.Scroll_To
                    (Runtime.Model,
                     (if Bar.Of_Text then Files.Input_Actions.Scroll_Quick_Look
                      else Files.Input_Actions.Scroll_Preview_Down),
                     Files.Rendering.Layouts.Auto_Scrolled_Lines
                       (Scrolled, (if Bar.Of_Text then Step else Step * Line), Bar.Maximum));
                  Refresh_Snapshot (Runtime);
               end if;
            end;
         end if;

         --  A pointer at rest over a text at rest asks for nothing, so a
         --  word a double click chose stays as it is.
         if X /= Runtime.Preview_Select_X or else Y /= Runtime.Preview_Select_Y
           or else Scrolled /= Runtime.Preview_Select_Scroll
         then
            Runtime.Preview_Select_X := X;
            Runtime.Preview_Select_Y := Y;
            Runtime.Preview_Select_Scroll := Scrolled;
            Files.Interaction.Apply_Input_Action
              (Model         => Runtime.Model,
               Settings      => Runtime.Settings,
               Settings_Path => To_String (Runtime.Settings_Path),
               Action        =>
                 (Kind           => Files.Input_Actions.Preview_Text_Input_Action,
                  Spot           => Dialogs.Preview_Spot_At (Look, Panel, Layout, X, Y, Line),
                  Extend_To_Spot => True,
                  others         => <>),
               Modifiers     => Guikit.Input.No_Modifiers,
               Result        => Result);
         end if;
      end;
   end Update_Preview_Select_Drag;

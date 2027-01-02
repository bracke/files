with Files.UI_Types;
with Files.Rendering;
with Files.Model.Tabs;
with Files.Controller;
with Files.Preference_Types;
with Files.Events;
with Files.Interaction;
with Files.Rendering.Hit;
with Files.Rendering.Layouts;
with Files.Rendering.Layouts.Dialogs;
with Files.Model.Quick_Look;
with Files.Model.Playback;

package body Files.Application.Windows.Gestures is

   use type Files.UI_Types.Focus_Target;
   use Ada.Strings.Unbounded;
   use type Glfw.Size;
   use type Files.Commands.Command_Id;
   use type Files.Preference_Types.Detail_Column;

   procedure Set_Shown_Zoom (Runtime : in out Runtime_Window; Percent : Positive; Snap : Boolean) is
      Result : Files.Interaction.Interaction_Result;
   begin
      if Files.Model.Quick_Look.Is_Window (Runtime.Model) then
         Files.Controller.Set_Preview_Zoom (Runtime.Model, Percent, Snap);
         return;
      end if;
      Files.Interaction.Set_Icon_Zoom_To
        (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Percent, Result);
      if Result.Settings_Changed then
         Runtime.Held_At := Ada.Real_Time.Clock;
      end if;
   end Set_Shown_Zoom;

   --  Set the zoom of the slider pressed or held to where X, in framebuffer
   --  pixels, is along it.
   procedure Zoom_Slider_To (Runtime : in out Runtime_Window; X : Integer) is
      Line_Height : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
      Width       : constant Natural := Runtime.Cached_Frame.Layout.Width;
   begin
      Set_Shown_Zoom
        (Runtime,
         (if Files.Model.Quick_Look.Is_Window (Runtime.Model)
          then Files.Rendering.Layouts.Zoom_At_X
            (X,
             Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bottom_Bar
               (Runtime.View.Snapshots (Hit_Slot (Runtime)).Quick_Look, Width, Line_Height).Slider,
             Line_Height,
             Files.Rendering.Layouts.Preview_Zoom_Limits)
          else Files.Rendering.Layouts.Zoom_At_X
            (X,
             Files.Rendering.Layouts.Zoom_Slider_Of
               (Files.Rendering.Layouts.Calculate_Bottom_Bar_Layout
                  (Width, Runtime.View.Snapshots (Hit_Slot (Runtime)).Sort_Field, Line_Height)),
             Line_Height,
             Files.Rendering.Layouts.Icon_Zoom_Limits)),
         Snap => True);
   end Zoom_Slider_To;

   --  Move the sound bar's slider held to where X, in framebuffer pixels, is
   --  along it.
   procedure Sound_Slider_To (Runtime : in out Runtime_Window; X : Integer) is
      Line_Height : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
      Snapshot    : Files.Rendering.View_Snapshot renames Runtime.View.Snapshots (Hit_Slot (Runtime));
      Bar         : constant Files.Rendering.Layouts.Dialogs.Sound_Bar_Layout :=
        Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
          (Runtime.Cached_Frame.Layout, Line_Height, Whole => Snapshot.Preview_Window,
           Sound => Snapshot.Quick_Look.Sound.Shown,
             Switch => Snapshot.Quick_Look.Sound.Switch not in Files.Sound_Types.No_Switch).Sound_Bar;
   begin
      case Runtime.Sound_Slider is
         when Files.Sound_Types.No_Slider =>
            null;
         when Files.Sound_Types.Position_Slider =>
            Files.Controller.Set_Preview_Position
              (Runtime.Model,
               Files.Rendering.Layouts.Dialogs.Slider_Value_At
                 (X, Bar.Position, Line_Height, Files.Model.Playback.Length (Runtime.Model)),
               Settled => False);
         when Files.Sound_Types.Volume_Slider =>
            Files.Controller.Set_Preview_Volume
              (Runtime.Model,
               Files.Rendering.Layouts.Dialogs.Slider_Value_At
                 (X, Bar.Volume, Line_Height, Files.Sound_Types.Full_Volume));
      end case;
   end Sound_Slider_To;

   procedure Arm
     (Runtime : in out Runtime_Window;
      Action  : Files.Input_Actions.Input_Action;
      Armed   : out Boolean) is
   begin
      Armed := True;
      case Action.Kind is
         --  The scrollbar drag follows the pointer from the anchor where the
         --  thumb was grabbed (Update_Scrollbar_Drag).
         when Files.Input_Actions.Scrollbar_Drag_Begin_Input_Action =>
            Runtime.Scrollbar_Drag_Target := Action.Scroll_Area;
            Runtime.Scrollbar_Drag_Anchor := Action.Scroll_Drag_Anchor;
            Runtime.Image_Drag_Middle := False;
            Runtime.Image_Drag_X :=
              Window_Policy.Frame_X (Runtime.Press_X, Runtime.Cached_Frame.Layout.Width)
              + Files.Model.Quick_Look.Scroll_X (Runtime.Model);
            Runtime.Image_Drag_Y := Runtime.Press_Y + Files.Model.Quick_Look.Scroll_Y (Runtime.Model);

         --  The press sets the zoom, which then follows the pointer per frame
         --  (Update_Zoom_Slider_Drag).
         when Files.Input_Actions.Zoom_Slider_Begin_Input_Action =>
            Runtime.Zoom_Slider_Held := True;
            Zoom_Slider_To (Runtime, Action.Origin_X);

         --  So does a slider of a sound bar; a sound is played from the place
         --  it was moved to once that is let go (Update_Sound_Slider_Drag).
         when Files.Input_Actions.Sound_Slider_Begin_Input_Action =>
            Runtime.Sound_Slider := Action.Slider;
            Sound_Slider_To (Runtime, Action.Slider_X);

         --  The resize is applied per frame (Update_Column_Resize_Drag).
         when Files.Input_Actions.Column_Resize_Begin_Input_Action =>
            Runtime.Column_Resize.Active := True;
            Runtime.Column_Resize.Changed := False;
            Runtime.Column_Resize.Target := Action.Column;
            Runtime.Column_Resize.Origin_X := Action.Origin_X;
            Runtime.Column_Resize.Origin_W := Action.Column_Width;

         --  The drop, or the sort a press without a drag makes, is applied
         --  at release (Update_Column_Reorder_Drag).
         when Files.Input_Actions.Column_Reorder_Begin_Input_Action =>
            Runtime.Column_Reorder.Active := True;
            Runtime.Column_Reorder.Target := Action.Column;
            Runtime.Column_Reorder.Origin_X := Action.Origin_X;
            Runtime.Column_Reorder.Started := False;
            Runtime.Column_Reorder.Sort := Action.Sort_Command;

         --  The selection is applied per frame (Update_Marquee_Drag). The
         --  selection before the press is kept, so an additive drag unions
         --  with it however often the band is applied again; the origin is
         --  on the frame on screen, so it is anchored to that frame's scroll.
         when Files.Input_Actions.Marquee_Begin_Input_Action =>
            declare
               Slot : constant Snapshot_Slot := Hit_Slot (Runtime);
            begin
               Runtime.Marquee.Scroll_Pixels :=
                 Files.Rendering.Layouts.Calculate_Main_View_Layout
                   (Runtime.View.Snapshots (Slot),
                    Runtime.Cached_Frame.Layout,
                    Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size)).Scroll_Pixels;
            end;
            Runtime.Marquee.Active := True;
            Runtime.Marquee.Moved := False;
            Runtime.Marquee.Last_X := Integer'First;
            Runtime.Marquee.Last_Scroll := Files.Model.Main_View_Scroll_Lines (Runtime.Model);
            Runtime.Marquee.Origin_X := Action.Origin_X;
            Runtime.Marquee.Origin_Y := Action.Origin_Y;
            Runtime.Marquee.Additive := Action.Additive;
            Runtime.Marquee.Base := Files.Interaction.Marquee_Base (Runtime.Model);
            Runtime.Marquee.Base_Rows_Known := False;
            Runtime.Marquee.Base_Rows.Clear;
            Runtime.Marquee.Rect_X := 0;
            Runtime.Marquee.Rect_Y := 0;
            Runtime.Marquee.Rect_W := 0;
            Runtime.Marquee.Rect_H := 0;

         when others =>
            Armed := False;
      end case;
   end Arm;

   procedure Update_Scrollbar_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
 is separate;

   --  End a column-resize drag. Its moves resized the column in memory only;
   --  the settings file is written once, here.
   procedure End_Column_Resize_Drag (Runtime : in out Runtime_Window) is
   begin
      if Runtime.Column_Resize.Active then
         Files.Interaction.End_Column_Resize
           (Model         => Runtime.Model,
            Settings      => Runtime.Settings,
            Settings_Path => To_String (Runtime.Settings_Path),
            Changed       => Runtime.Column_Resize.Changed);
      end if;
      Runtime.Column_Resize.Active := False;
      Runtime.Column_Resize.Changed := False;
   end End_Column_Resize_Drag;

   procedure Update_Column_Resize_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is
      Result : Files.Interaction.Interaction_Result;
   begin
      if not Runtime.Column_Resize.Active then
         return;
      elsif not Mouse_Down or else Geometry.Window_W = 0 or else Geometry.Frame_W = 0 then
         End_Column_Resize_Drag (Runtime);
         return;
      end if;

      Files.Interaction.Apply_Column_Resize
        (Model        => Runtime.Model,
         Settings     => Runtime.Settings,
         Column       => Runtime.Column_Resize.Target,
         Origin_X     => Runtime.Column_Resize.Origin_X,
         Origin_Width => Runtime.Column_Resize.Origin_W,
         Current_X    => Files.Application.Window_Policy.Scale_X (Cursor_X, Geometry.Window_W, Geometry.Frame_W),
         Result       => Result,
         Line_Height  =>
           Files.Rendering.Item_Line_Height
             (Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size), Files.Preference_Types.Details,
              Runtime.Settings.Icon_Zoom (Files.Preference_Types.Details)));
      if Result.Settings_Changed then
         Runtime.Column_Resize.Changed := True;
      end if;
   end Update_Column_Resize_Drag;

   procedure Update_Column_Reorder_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is separate;

   --  A zoom slider held: the zoom where the pointer is along it.
   procedure Update_Zoom_Slider_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean) is
   begin
      if not Runtime.Zoom_Slider_Held then
         return;
      elsif not Mouse_Down or else Geometry.Window_W = 0 or else Geometry.Frame_W = 0 then
         Runtime.Zoom_Slider_Held := False;
         return;
      end if;
      Zoom_Slider_To
        (Runtime, Files.Application.Window_Policy.Scale_X (Cursor_X, Geometry.Window_W, Geometry.Frame_W));
   end Update_Zoom_Slider_Drag;

   procedure Update_Sound_Slider_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean) is
   begin
      if Runtime.Sound_Slider in Files.Sound_Types.No_Slider then
         return;
      elsif not Mouse_Down or else Geometry.Window_W = 0 or else Geometry.Frame_W = 0 then
         if Runtime.Sound_Slider in Files.Sound_Types.Position_Slider then
            Files.Controller.Set_Preview_Position
              (Runtime.Model, Files.Model.Playback.Position (Runtime.Model), Settled => True);
         end if;
         Runtime.Sound_Slider := Files.Sound_Types.No_Slider;
         return;
      end if;
      Sound_Slider_To
        (Runtime, Files.Application.Window_Policy.Scale_X (Cursor_X, Geometry.Window_W, Geometry.Frame_W));
   end Update_Sound_Slider_Drag;

   procedure Update_Marquee_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
 is separate;

   --  The pointer dragged from a press in a text field selects its text
   --  from where the press put the caret to where the pointer is.
   procedure Update_Field_Select_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is
      use type Files.Input_Actions.Input_Action_Kind;
   begin
      if Runtime.Field_Select = Files.UI_Types.Focus_None then
         return;
      elsif not Mouse_Down or else Geometry.Window_W = 0 or else Geometry.Frame_W = 0
        or else Files.Model.Focus (Runtime.Model) /= Runtime.Field_Select
      then
         Runtime.Field_Select := Files.UI_Types.Focus_None;
         return;
      end if;

      declare
         X    : constant Natural :=
           Files.Application.Window_Policy.Scale_X (Cursor_X, Geometry.Window_W, Geometry.Frame_W);
         Line : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
         Action : constant Files.Input_Actions.Input_Action :=
           (if Runtime.Field_Select = Files.UI_Types.Focus_Rename_Input
            then Files.Events.Rename_Drag_Action
                   (Snapshot    => Runtime.View.Snapshots (Hit_Slot (Runtime)),
                    Item_Index  => Runtime.Rename_Select_Item,
                    X           => X,
                    Width       => Natural (Geometry.Frame_W),
                    Height      => Natural (Geometry.Frame_H),
                    Line_Height => Line)
            elsif Runtime.Field_Select in Files.UI_Types.Focus_Command_Palette | Files.UI_Types.Focus_Settings_Input
                                           | Files.UI_Types.Focus_Regexp_Helper
            then Files.Interaction.Overlay_Text_Drag (Runtime.Model, X)
            else Files.Events.Field_Drag_Action
                   (Snapshot    => Runtime.View.Snapshots (Hit_Slot (Runtime)),
                    Frame       => Runtime.Cached_Frame,
                    Target      => Runtime.Field_Select,
                    X           => X,
                    Width       => Natural (Geometry.Frame_W),
                    Line_Height => Line));
         Result : Files.Interaction.Interaction_Result;
      begin
         if Action.Kind /= Files.Input_Actions.Text_Click_Input_Action then
            Runtime.Field_Select := Files.UI_Types.Focus_None;
         elsif not Runtime.Field_Select_Moved and then X = Runtime.Press_X then
            null;
         elsif Action.Cursor_Position /= Runtime.Rename_Select_Last then
            Runtime.Field_Select_Moved := True;
            Runtime.Rename_Select_Last := Action.Cursor_Position;
            Files.Interaction.Apply_Input_Action
              (Model         => Runtime.Model,
               Settings      => Runtime.Settings,
               Settings_Path => To_String (Runtime.Settings_Path),
               Action        => Action,
               Modifiers     => Guikit.Input.No_Modifiers,
               Result        => Result);
         end if;
      end;
   end Update_Field_Select_Drag;

   --  The pointer dragged from a press on a preview's text selects up to
   --  where it is; held past the text's top or bottom it scrolls on.
   procedure Update_Preview_Select_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is separate;

   --  Pointer gestures are tracked outside the model so they can update every
   --  frame.  If a keyboard shortcut opens an overlay while the button remains
   --  held, cancel every background gesture before its next update; otherwise
   --  scrolling, selection, or column settings can continue changing invisibly.
   procedure Cancel_Background_Gestures_For_Overlay
     (Runtime : in out Runtime_Window)
   is
      Top : Files.Model.Input_Overlay;
   begin
      if not Files.Model.Topmost_Overlay (Runtime.Model, Top) then
         return;
      end if;

      Runtime.Drag_Source_Index := 0;
      --  Nor is a text field of the overlay's own one.
      if Runtime.Field_Select
         /= (case Top is
                when Files.UI_Types.Quick_Look_Overlay      => Files.UI_Types.Focus_Preview_Search,
                when Files.UI_Types.Command_Palette_Overlay => Files.UI_Types.Focus_Command_Palette,
                when Files.UI_Types.Settings_Pane_Overlay   => Files.UI_Types.Focus_Settings_Input,
                when Files.UI_Types.Regexp_Helper_Overlay   => Files.UI_Types.Focus_Regexp_Helper,
                when others                                 => Files.UI_Types.Focus_None)
      then
         Runtime.Field_Select := Files.UI_Types.Focus_None;
      end if;
      if Files.UI_Types."/=" (Top, Files.UI_Types.Quick_Look_Overlay) then
         Runtime.Preview_Select := False;
         Runtime.Sound_Slider := Files.Sound_Types.No_Slider;
      end if;
      --  The overlay's own scrollbar is no background: that drag goes on.
      if not Files.Application.Window_Policy.Keeps_Scrollbar_Drag (Runtime.Scrollbar_Drag_Target, Top) then
         Runtime.Scrollbar_Drag_Target := Files.Input_Actions.No_Scroll_Target;
         Runtime.Scrollbar_Drag_Anchor := 0;
      end if;
      End_Column_Resize_Drag (Runtime);
      --  Nor is the slider of a preview's own window.
      if Files.UI_Types."/=" (Top, Files.UI_Types.Quick_Look_Overlay)
        or else not Files.Model.Quick_Look.Is_Window (Runtime.Model)
      then
         Runtime.Zoom_Slider_Held := False;
      end if;
      Runtime.Column_Reorder.Active := False;
      Runtime.Column_Reorder.Started := False;
      Runtime.Column_Reorder.Sort := Files.Commands.No_Command;
      Runtime.Marquee.Active := False;
      Runtime.Marquee.Moved := False;
      Runtime.Marquee.Base.Clear;
      Runtime.Marquee.Base_Rows_Known := False;
      Runtime.Marquee.Base_Rows.Clear;
      Runtime.Marquee.Rect_X := 0;
      Runtime.Marquee.Rect_Y := 0;
      Runtime.Marquee.Rect_W := 0;
      Runtime.Marquee.Rect_H := 0;
   end Cancel_Background_Gestures_For_Overlay;

   procedure Read_Cursor (Runtime : Runtime_Window; X, Y : out Glfw.Input.Mouse.Coordinate) is
   begin
      if Runtime.Handle.Pointer_Placed then
         X := Runtime.Handle.Placed_X;
         Y := Runtime.Handle.Placed_Y;
      else
         Glfw.Windows.Get_Cursor_Pos (As_Window (Runtime.Handle), X, Y);
      end if;
   end Read_Cursor;

   function Tab_Bar_Hit
     (Runtime  : in out Runtime_Window;
      Geometry : Window_Geometry;
      X, Y     : Natural)
      return Files.Rendering.Layouts.Tabs.Tab_Hit
   is
      Layout : constant Files.Rendering.Layout_Metrics := Hit_Layout (Runtime, Geometry);
      Slot   : constant Snapshot_Slot := Hit_Slot (Runtime);
   begin
      return
        Files.Rendering.Layouts.Tabs.Hit_At
          (Layout, Files.Rendering.Layouts.Tabs.Strip_Of (Runtime.View.Snapshots (Slot), Layout), X, Y);
   end Tab_Bar_Hit;

   procedure Scroll_Tab_Bar (Runtime : in out Runtime_Window; By : Integer) is
      --  Held to the tabs there are; Host_Tabs holds it to those that fill
      --  the bar.
      Last : constant Positive := Files.Model.Tabs.Count (Runtime.Model);
      Step : constant Integer := Integer'Max (-Last, Integer'Min (Last, By));
   begin
      Runtime.Tab_Bar.First := Integer'Max (1, Integer'Min (Last, Runtime.Tab_Bar.First + Step));
   end Scroll_Tab_Bar;

   procedure Press_Tab_Bar
     (Runtime : in out Runtime_Window;
      Hit     : Files.Rendering.Layouts.Tabs.Tab_Hit)
   is
      use type Files.Rendering.Layouts.Tabs.Tab_Part;
      --  A page less one tab, which stays in view to go by.
      Page : constant Positive := Integer'Max (1, Runtime.Tab_Bar.Shown - 1);
   begin
      case Hit.Part is
         when Files.Rendering.Layouts.Tabs.No_Part =>
            null;
         when Files.Rendering.Layouts.Tabs.Tab_Part_Name | Files.Rendering.Layouts.Tabs.Tab_Part_Close =>
            Files.Controller.Ask_For_Tab
              (Runtime.Model, Hit.Tab, Close => Hit.Part = Files.Rendering.Layouts.Tabs.Tab_Part_Close);
         when Files.Rendering.Layouts.Tabs.New_Button =>
            Dispatch_Click_Action
              (Runtime,
               (Kind => Files.Input_Actions.Command_Input_Action, Command => Files.Commands.New_Tab_Command),
               Guikit.Input.No_Modifiers);
         when Files.Rendering.Layouts.Tabs.Earlier_Button =>
            Scroll_Tab_Bar (Runtime, -Page);
         when Files.Rendering.Layouts.Tabs.Later_Button =>
            Scroll_Tab_Bar (Runtime, Page);
      end case;
   end Press_Tab_Bar;

   function Tab_Drop_At
     (Runtime  : in out Runtime_Window;
      From     : Positive;
      Cursor_X : Glfw.Input.Mouse.Coordinate;
      Cursor_Y : Glfw.Input.Mouse.Coordinate;
      Geometry : Window_Geometry)
      return Tab_Drop
   is
      use type Glfw.Input.Mouse.Coordinate;
      Count  : constant Positive := Files.Model.Tabs.Count (Runtime.Model);
      Layout : constant Files.Rendering.Layout_Metrics := Hit_Layout (Runtime, Geometry);
      Bar    : constant Natural :=
        Files.Rendering.Layouts.Tab_Bar_Rows_Height
          (Runtime.View.Snapshots (Hit_Slot (Runtime)), Layout.Line_Height);
      Bar_Y  : constant Natural := Files.Rendering.Layouts.Tab_Bar_Y;
      X      : constant Natural :=
        Files.Application.Window_Policy.Scale_X (Cursor_X, Geometry.Window_W, Geometry.Frame_W);
      Y      : constant Natural :=
        Files.Application.Window_Policy.Scale_Coordinate (Cursor_Y, Geometry.Window_H, Geometry.Frame_H);
      Off    : constant Boolean :=
        Cursor_X < 0.0 or else Cursor_Y < 0.0
        or else Cursor_X >= Glfw.Input.Mouse.Coordinate (Geometry.Window_W)
        or else Cursor_Y >= Glfw.Input.Mouse.Coordinate (Geometry.Window_H);
      Hit    : Files.Rendering.Layouts.Tabs.Tab_Hit;
      Over   : Natural;
   begin
      if Bar = 0 or else From > Count then
         return (others => <>);
      elsif Count < 2 then
         return (Target => 0, Window => Off);
      end if;
      Hit := Tab_Bar_Hit (Runtime, Geometry, X, Y);
      --  On a scroll button: past the tabs shown on that side.
      Over :=
        (case Hit.Part is
            when Files.Rendering.Layouts.Tabs.Earlier_Button => Integer'Max (1, Runtime.Tab_Bar.First - 1),
            when Files.Rendering.Layouts.Tabs.Later_Button   =>
              Natural'Min (Count, Runtime.Tab_Bar.First + Runtime.Tab_Bar.Shown),
            when others                                      => Hit.Tab);
      if Over /= 0 then
         return (Target => (if Over /= From then Over else 0), Window => False);
      elsif not Off and then Y >= Bar_Y and then Y < Bar_Y + Bar then
         --  On the bar past the last tab: last.
         return (Target => (if From /= Count then Count else 0), Window => False);
      elsif Off or else Y >= Layout.Main_Y then
         return (Target => 0, Window => True);
      end if;
      return (others => <>);
   end Tab_Drop_At;

   function Join_Place (Runtime : in out Runtime_Window; X, Y : Glfw.Input.Mouse.Coordinate) return Natural is
      Geometry : constant Window_Geometry := Geometry_Of (Runtime);
      Top      : Files.Model.Input_Overlay;
   begin
      if Geometry.Frame_W = 0 or else Geometry.Frame_H = 0
        or else not Files.Application.Window_Policy.Cursor_Is_Inside_Window
          (X, Y, Geometry.Window_W, Geometry.Window_H)
        or else Files.Model.Topmost_Overlay (Runtime.Model, Top)
      then
         return 0;
      end if;
      declare
         Layout : constant Files.Rendering.Layout_Metrics := Hit_Layout (Runtime, Geometry);
         Strip  : constant Files.Rendering.Layouts.Tabs.Tab_Strip :=
           Files.Rendering.Layouts.Tabs.Strip_Of (Runtime.View.Snapshots (Hit_Slot (Runtime)), Layout);
         At_X   : constant Natural :=
           Files.Application.Window_Policy.Scale_X (X, Geometry.Window_W, Geometry.Frame_W);
         At_Y   : constant Natural :=
           Files.Application.Window_Policy.Scale_Coordinate (Y, Geometry.Window_H, Geometry.Frame_H);
         Over   : constant Natural := Files.Rendering.Layouts.Tabs.Hit_At (Layout, Strip, At_X, At_Y).Tab;
      begin
         if Strip.Count = 0 or else At_Y >= Layout.Main_Y then
            return 0;
         elsif Over = 0 then
            return Strip.Count + 1;
         end if;
         declare
            Place : constant Files.Rendering.Layouts.Tabs.Tab_Place :=
              Files.Rendering.Layouts.Tabs.Place_Of (Strip, Over);
         begin
            return (if At_X < Place.X + Place.Width / 2 then Over else Over + 1);
         end;
      end;
   end Join_Place;

   --  How long a tab is held over a scroll button before the bar scrolls,
   --  and then from one tab to the next.
   Drag_Scroll_Wait : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (350);
   Drag_Scroll_Step : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (200);

   --  While a tab is dragged, the model knows where it would go, for the
   --  tab bar to mark; once let go, nowhere.
   procedure Update_Tab_Drag
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean)
   is
      Drop : Tab_Drop;
      Part : Files.Rendering.Layouts.Tabs.Tab_Part := Files.Rendering.Layouts.Tabs.No_Part;
      Now  : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      use type Ada.Real_Time.Time;
   begin
      if Runtime.Tab_Drag /= 0 and then Mouse_Down and then Runtime.Handle.Drag_Moved then
         Drop := Tab_Drop_At (Runtime, Runtime.Tab_Drag, Cursor_X, Cursor_Y, Geometry);
         if Files.Application.Window_Policy.Cursor_Is_Inside_Window
           (Cursor_X, Cursor_Y, Geometry.Window_W, Geometry.Window_H)
         then
            Part :=
              Tab_Bar_Hit
                (Runtime, Geometry,
                 Files.Application.Window_Policy.Scale_X (Cursor_X, Geometry.Window_W, Geometry.Frame_W),
                 Files.Application.Window_Policy.Scale_Coordinate (Cursor_Y, Geometry.Window_H, Geometry.Frame_H)).Part;
         end if;
      end if;
      --  Held over a scroll button, the bar scrolls a tab at a time.
      if Part not in Files.Rendering.Layouts.Tabs.Earlier_Button | Files.Rendering.Layouts.Tabs.Later_Button then
         Runtime.Tab_Scroll_At := Ada.Real_Time.Time_Last;
      elsif Runtime.Tab_Scroll_At = Ada.Real_Time.Time_Last then
         Runtime.Tab_Scroll_At := Now + Drag_Scroll_Wait;
      elsif Now >= Runtime.Tab_Scroll_At then
         Runtime.Tab_Scroll_At := Now + Drag_Scroll_Step;
         Scroll_Tab_Bar (Runtime, (if Part in Files.Rendering.Layouts.Tabs.Earlier_Button then -1 else 1));
      end if;
      if Runtime.Tab_Drag = 0 and then Runtime.Join_Mark /= 0 then
         Files.Controller.Show_Tab_Drag (Runtime.Model, Runtime.Join_Mark, Window => False, Joins => True);
      else
         --  The only tab has a window of its own already.
         Files.Controller.Show_Tab_Drag
           (Runtime.Model, Drop.Target, Drop.Window and then Files.Model.Tabs.Count (Runtime.Model) > 1);
      end if;
   end Update_Tab_Drag;

   procedure Update
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean) is
   begin
      Update_Tab_Drag (Runtime, Cursor_X, Cursor_Y, Geometry, Mouse_Down);
      Cancel_Background_Gestures_For_Overlay (Runtime);
      Update_Scrollbar_Drag (Runtime, Cursor_X, Cursor_Y, Geometry, Mouse_Down);
      Update_Column_Resize_Drag (Runtime, Cursor_X, Geometry, Mouse_Down);
      Update_Zoom_Slider_Drag (Runtime, Cursor_X, Geometry, Mouse_Down);
      Update_Sound_Slider_Drag (Runtime, Cursor_X, Geometry, Mouse_Down);
      Update_Column_Reorder_Drag (Runtime, Cursor_X, Cursor_Y, Geometry, Mouse_Down);
      Update_Marquee_Drag (Runtime, Cursor_X, Cursor_Y, Geometry, Mouse_Down);
      Update_Field_Select_Drag (Runtime, Cursor_X, Geometry, Mouse_Down);
      Update_Preview_Select_Drag (Runtime, Cursor_X, Cursor_Y, Geometry, Mouse_Down);
   end Update;

end Files.Application.Windows.Gestures;

with Ada.Command_Line;
with Ada.Real_Time;
with Ada.Strings.Unbounded;

with Glfw;
with Glfw.Input.Keys;
with Glfw.Input.Keys.Codes;
with Glfw.Input.Mouse;
with Glfw.Windows;
with Glfw.Windows.Clipboard;
with Glfw.Windows.Content_Scale;

with Guikit.Display_Scale;
with Guikit.Draw;
with Guikit.Input;
with Guikit.Input.Mouse_Buttons;
with Guikit.Input.Pending;
with Guikit.Layout;
with Guikit.Text;
with Guikit.Utf8;
with Guikit.Vulkan;

with Hostkit.Fs;

with Files.Application.Window_Icon;
with Files.Application.Window_Policy;
with Files.Application.Window_System;
with Files.Controller.Clipboard_Text;
with Files.Diagnostics;
with Files.Diff_Frames;
with Files.Diffing;
with Files.Fonts;
with Files.Rendering;
with Files.Settings;
with Files.Settings.Storage;
with Files.Timing;

package body Files.Application.Diff_Window is

   Base_Width  : constant := 1100;
   Base_Height : constant := 700;

   --  A tooltip shows once the pointer has lain this long within a few
   --  pixels.
   Tooltip_Delay     : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (500);
   Tooltip_Rest_Slop : constant := 4;

   --  How often a selection dragged past the texts' edges scrolls on.
   Scroll_Pace : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (50);

   --  The renderers: limited, so held by reference in the window.
   type Renderers is limited record
      Vulkan : Guikit.Vulkan.Vulkan_Renderer;
      Text   : Guikit.Text.Renderer;
   end record;

   type Renderers_Access is access Renderers;

   --  The window: its input waits in a queue the loop drains each frame
   --  (Guikit.Input.Pending), and it draws when the window system asks
   --  during a resize by dragging, which runs inside the wait for events.
   --
   --  It holds all that one comparison's window needs: the renderers, what
   --  is shown, the theme and the row height at the display's scale, and
   --  Waiting: whether the loop is inside its wait for events, the only
   --  time Refresh may draw.
   type Diff_Window_Type is new Guikit.Input.Pending.Pending_Window with record
      Draw        : Renderers_Access;
      View        : Files.Diff_Frames.State;
      Theme       : Guikit.Draw.Theme_Kind := Guikit.Draw.Theme_Dark;
      Base_Line   : Positive := Guikit.Layout.Reference_Line_Height;
      --  The font setting's path; empty for automatic.
      Font_Setting : Ada.Strings.Unbounded.Unbounded_String;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Scale       : Float := 0.0;
      Waiting     : Boolean := False;
      --  The pointer as the last frame showed it, and since when it lies
      --  where it rests.
      Pointer     : Files.Diff_Frames.Pointer_State;
      Rest_X      : Integer := -1;
      Rest_Y      : Integer := -1;
      Rest_Since  : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      --  The presses in a row (Window_Policy.Click_In_Row), and where and
      --  when the last was.
      Clicks      : Natural := 0;
      Click_X     : Integer := -1;
      Click_Y     : Integer := -1;
      Click_Time  : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Scrolled_At : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end record;

   overriding procedure Refresh (Object : not null access Diff_Window_Type);

   type Window_Access is access all Diff_Window_Type;

   function As_Window (Handle : Window_Access) return Glfw.Windows.Window_Reference is
     (Glfw.Windows.Window_Reference (Handle));

   procedure Load_Fonts (Handle : Window_Access) is
      Fallbacks : Guikit.Text.Font_Path_Vectors.Vector;
      Ignored   : Guikit.Draw.Text_Render_Status;
      pragma Unreferenced (Ignored);
   begin
      for Path of Files.Fonts.Fallback_Font_Paths loop
         Fallbacks.Append (Ada.Strings.Unbounded.To_String (Path));
      end loop;
      Ignored :=
        Guikit.Text.Initialize
          (Handle.Draw.Text, Files.Fonts.Font_Path_For (Ada.Strings.Unbounded.To_String (Handle.Font_Setting)),
           Fallbacks,
           Pixel_Size   => Positive'Max (1, Handle.Line_Height * 4 / 5),
           Cell_Width   => Guikit.Layout.Caret_Advance_Width (Handle.Line_Height),
           Cell_Height  => Handle.Line_Height,
           Atlas_Width  => 1024,
           Atlas_Height => 1024);
   end Load_Fonts;

   --  Follow the display's scale: the rows and the fonts are made again at
   --  a new one. True when it changed.
   function Follow_Scale (Handle : Window_Access) return Boolean is
      X_Scale, Y_Scale   : Float;
      Window_W, Window_H : Glfw.Size;
      Frame_W, Frame_H   : Glfw.Size;
   begin
      Glfw.Windows.Content_Scale.Get (As_Window (Handle), X_Scale, Y_Scale);
      Glfw.Windows.Get_Size (As_Window (Handle), Window_W, Window_H);
      Glfw.Windows.Get_Framebuffer_Size (As_Window (Handle), Frame_W, Frame_H);
      declare
         New_Scale : constant Float :=
           Guikit.Display_Scale.Display_Scale
             (Natural (Frame_W), Natural (Window_W), Float'Max (X_Scale, Y_Scale),
              (if Handle.Scale = 0.0 then 1.0 else Handle.Scale));
      begin
         if New_Scale = Handle.Scale then
            return False;
         end if;
         Handle.Scale := New_Scale;
         Handle.Line_Height := Guikit.Display_Scale.Scaled (Handle.Base_Line, Handle.Scale);
         Load_Fonts (Handle);
         return True;
      end;
   end Follow_Scale;

   --  A pointer position in framebuffer pixels, which the frame is drawn in.
   function To_Frame (Handle : Window_Access; Coordinate : Integer) return Integer is
      Window_W, Window_H : Glfw.Size;
      Frame_W, Frame_H   : Glfw.Size;
   begin
      if Coordinate < 0 then
         return Coordinate;
      end if;
      Glfw.Windows.Get_Size (As_Window (Handle), Window_W, Window_H);
      Glfw.Windows.Get_Framebuffer_Size (As_Window (Handle), Frame_W, Frame_H);
      return Integer
        (Float (Coordinate) * Guikit.Display_Scale.Pixel_Ratio (Natural (Frame_W), Natural (Window_W), 1.0));
   end To_Frame;

   function Current_Layout (Handle : Window_Access) return Files.Diff_Frames.Frame_Layout is
      Frame_W, Frame_H : Glfw.Size;
   begin
      Glfw.Windows.Get_Framebuffer_Size (As_Window (Handle), Frame_W, Frame_H);
      return Files.Diff_Frames.Layout_Of
        (Handle.View, Natural (Frame_W), Natural (Frame_H), Handle.Line_Height);
   end Current_Layout;

   procedure Draw_Frame (Handle : Window_Access) is
      Layout : constant Files.Diff_Frames.Frame_Layout := Current_Layout (Handle);
   begin
      Guikit.Vulkan.Ensure_Ready (Handle.Draw.Vulkan, As_Window (Handle), Layout.Width, Layout.Height);
      if not Guikit.Vulkan.Swapchain_Ready (Handle.Draw.Vulkan) then
         return;
      end if;
      declare
         Drawn    : Files.Diff_Frames.Frame;
         No_Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
         Metrics  : constant Guikit.Draw.Layout_Metrics :=
           (Width => Layout.Width, Height => Layout.Height, Line_Height => Handle.Line_Height, others => 0);
         Status   : Guikit.Vulkan.Vulkan_Status;
         pragma Unreferenced (Status);
      begin
         Handle.Pointer.X := To_Frame (Handle, Handle.Mouse_X);
         Handle.Pointer.Y := To_Frame (Handle, Handle.Mouse_Y);
         Files.Diff_Frames.Build (Handle.View, Layout, Handle.Pointer, Drawn);
         Status :=
           Guikit.Vulkan.Present_Frame
             (Handle.Draw.Vulkan,
              Guikit.Vulkan.Build_Submission
                (Drawn.Rectangles, Drawn.Triangles, No_Icons, Drawn.Overlay_Rectangles, Metrics, Handle.Theme,
                 Guikit.Text.Build_Glyphs (Handle.Draw.Text, Drawn.Text, Drawn.Overlay_Text)),
              Layout.Width, Layout.Height);
      end;
   end Draw_Frame;

   overriding procedure Refresh (Object : not null access Diff_Window_Type) is
   begin
      if not Object.Waiting then
         return;
      end if;
      --  Not re-entered: drawing may itself pump the window system.
      Object.Waiting := False;
      Draw_Frame (Window_Access (Object));
      Object.Waiting := True;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Application.Diff_Window");
         Object.Waiting := True;
   end Refresh;

   --  Whether the pointer has rested for a tooltip, held to where it began to
   --  rest; a press, a move past that and leaving the window start it anew.
   function Has_Rested (Handle : Window_Access) return Boolean is
      X    : constant Integer := To_Frame (Handle, Handle.Mouse_X);
      Y    : constant Integer := To_Frame (Handle, Handle.Mouse_Y);
      Slop : constant Natural := Guikit.Layout.Scaled (Tooltip_Rest_Slop, Handle.Line_Height);
      Now  : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
   begin
      if X < 0 or else Y < 0 or else Handle.Pointer.Press_X >= 0
        or else abs (X - Handle.Rest_X) > Slop or else abs (Y - Handle.Rest_Y) > Slop
      then
         Handle.Rest_X := X;
         Handle.Rest_Y := Y;
         Handle.Rest_Since := Now;
         return False;
      end if;
      return Files.Timing.Elapsed (Now, Handle.Rest_Since, Tooltip_Delay);
   end Has_Rested;

   --  Which press in a row one at a point is.
   function Next_Click (Handle : Window_Access; X, Y : Integer) return Positive is
      Now    : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Result : constant Positive :=
        Files.Application.Window_Policy.Click_In_Row
          (Handle.Clicks,
           Soon => not Files.Timing.Elapsed
                         (Now, Handle.Click_Time, Guikit.Input.Mouse_Buttons.Double_Click_Interval),
           Near => not Files.Application.Window_Policy.Is_Drag
                         (Long_Float (X - Handle.Click_X), Long_Float (Y - Handle.Click_Y),
                          Float'Max (1.0, Handle.Scale)));
   begin
      Handle.Clicks := Result;
      Handle.Click_X := X;
      Handle.Click_Y := Y;
      Handle.Click_Time := Now;
      return Result;
   end Next_Click;

   --  What a key does. True when the window is to close.
   function Key_Closes
     (Handle    : Window_Access;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean
   is
      use Guikit.Input;
      Layout  : constant Files.Diff_Frames.Frame_Layout := Current_Layout (Handle);
      View    : Files.Diff_Frames.State renames Handle.View;
      Control : constant Boolean := Control_Only (Modifiers);
      Alt     : constant Boolean := Modifiers = Modifier_Set'[Alt_Key => True, others => False];
      Plain   : constant Boolean := Modifiers = No_Modifiers;
      Page    : constant Integer := Integer'Max (1, Layout.View.Rows_Shown - 1);
   begin
      if View.Helper.Open and then Key in Key_V | Key_Insert
        and then (if Key = Key_V then Control else Modifiers = Modifier_Set'[Shift_Key => True, others => False])
      then
         Files.Diff_Frames.Type_Text
           (View, Layout, Files.Application.Window_System.Clipboard_Text (As_Window (Handle)));
      elsif Files.Diff_Frames.Helper_Key (View, Layout, Key, Modifiers) then
         null;  --  the regexp helper's own
      elsif Files.Diff_Frames.Menu_Key (View, Layout, Key, Modifiers) then
         null;  --  the menu's own
      elsif Files.Diff_Frames.Field_Key (View, Layout, Key, Modifiers) then
         null;  --  the search field's own
      elsif Key = Key_Escape and then Plain and then Files.Diff_Frames.Has_Selection (View) then
         Files.Diff_Frames.Clear_Selection (View);
      elsif (Key = Key_C or else Key = Key_Insert) and then Control then
         View.Copy_Wanted := Files.Diff_Frames.Has_Selection (View);
      elsif Key = Key_A and then Control then
         Files.Diff_Frames.Select_All (View);
      elsif Key = Key_F and then Control then
         Files.Diff_Frames.Focus_Search (View);
      elsif View.Searching
        and then ((Key = Key_V and then Control)
                  or else (Key = Key_Insert
                           and then Modifiers = Modifier_Set'[Shift_Key => True, others => False]))
      then
         Files.Diff_Frames.Type_Text
           (View, Layout, Files.Application.Window_System.Clipboard_Text (As_Window (Handle)));
      elsif Files.Diff_Frames.Search_Key (View, Layout, Key, Modifiers) then
         null;  --  the search's own
      elsif (Key = Key_Escape and then Plain) or else (Key = Key_W and then Control) then
         return Files.Diff_Frames.Close_Requested (View);
      elsif Key = Key_S and then Control then
         Files.Diff_Frames.Save (View);
      elsif Key = Key_Z and then Control then
         Files.Diff_Frames.Undo (View, Layout);
      elsif Key = Key_W and then Plain then
         Files.Diff_Frames.Toggle_Whitespace (View, Layout);
      elsif (Key = Key_N and then Plain) or else (Key = Key_Down and then (Control or else Alt)) then
         Files.Diff_Frames.Go (View, Layout, Forward => True);
      elsif (Key = Key_P and then Plain) or else (Key = Key_Up and then (Control or else Alt)) then
         Files.Diff_Frames.Go (View, Layout, Forward => False);
      elsif Key = Key_Right and then Alt then
         Files.Diff_Frames.Copy (View, Layout, View.Current_Change, Files.Diffing.Right_Side);
      elsif Key = Key_Left and then Alt then
         Files.Diff_Frames.Copy (View, Layout, View.Current_Change, Files.Diffing.Left_Side);
      elsif not Plain then
         null;
      elsif Key = Key_Down then
         Files.Diff_Frames.Scroll_By (View, Layout, 1);
      elsif Key = Key_Up then
         Files.Diff_Frames.Scroll_By (View, Layout, -1);
      elsif Key = Key_Page_Down or else Key = Key_Space then
         Files.Diff_Frames.Scroll_By (View, Layout, Page);
      elsif Key = Key_Page_Up then
         Files.Diff_Frames.Scroll_By (View, Layout, -Page);
      elsif Key = Key_Home then
         Files.Diff_Frames.Scroll_By (View, Layout, -(Integer'Last / 4), -(Integer'Last / 4));
      elsif Key = Key_End then
         Files.Diff_Frames.Scroll_By (View, Layout, Integer'Last / 4);
      elsif Key = Key_Right then
         Files.Diff_Frames.Scroll_By (View, Layout, 0, 4);
      elsif Key = Key_Left then
         Files.Diff_Frames.Scroll_By (View, Layout, 0, -4);
      end if;
      return False;
   end Key_Closes;

   procedure Run (Left : String; Right : String) is
      use type Glfw.Input.Mouse.Button;
      Handle        : constant Window_Access := new Diff_Window_Type;
      Home          : constant String := Hostkit.Fs.Home_Directory;
      Settings      : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Last_W        : Natural := 0;
      Last_H        : Natural := 0;
      Present_Grace : Natural := 0;
      Closing       : Boolean := False;
   begin
      if Home /= "" then
         declare
            Loaded : constant Files.Settings.Settings_Parse_Result :=
              Files.Settings.Storage.Load_File (Files.Settings.Storage.Configured_Settings_Path (Home));
         begin
            if Loaded.Success then
               Settings := Loaded.Settings;
            end if;
         end;
      end if;
      Handle.Theme :=
        (case Settings.Theme is
            when Files.Settings.Theme_Dark          => Guikit.Draw.Theme_Dark,
            when Files.Settings.Theme_Light         => Guikit.Draw.Theme_Light,
            when Files.Settings.Theme_High_Contrast => Guikit.Draw.Theme_High_Contrast);
      Handle.Draw := new Renderers;
      Handle.Base_Line := Files.Rendering.Cell_Height_For (Settings.Font_Pixel_Size);
      Handle.Font_Setting := Settings.Font_Path;
      Handle.View := Files.Diff_Frames.Open (Left, Right);

      Files.Application.Window_System.Start;
      Guikit.Vulkan.Configure_Window_Hints;
      Files.Application.Window_System.Name_Windows;
      Glfw.Windows.Init
        (As_Window (Handle), Glfw.Size (Base_Width), Glfw.Size (Base_Height),
         Files.Diff_Frames.Title (Handle.View));
      Files.Application.Window_Icon.Set (As_Window (Handle));
      Glfw.Windows.Content_Scale.Watch (As_Window (Handle));
      --  Where the framebuffer is the window's size on a scaled display
      --  (Windows, X11) the window is made larger by the scale.
      declare
         X_Scale, Y_Scale   : Float;
         Window_W, Window_H : Glfw.Size;
         Frame_W, Frame_H   : Glfw.Size;
      begin
         Glfw.Windows.Content_Scale.Get (As_Window (Handle), X_Scale, Y_Scale);
         Glfw.Windows.Get_Size (As_Window (Handle), Window_W, Window_H);
         Glfw.Windows.Get_Framebuffer_Size (As_Window (Handle), Frame_W, Frame_H);
         if Float'Max (X_Scale, Y_Scale) > 1.0 and then Natural (Frame_W) <= Natural (Window_W) then
            Glfw.Windows.Set_Size
              (As_Window (Handle),
               Glfw.Size (Guikit.Display_Scale.Scaled (Base_Width, Float'Max (X_Scale, Y_Scale))),
               Glfw.Size (Guikit.Display_Scale.Scaled (Base_Height, Float'Max (X_Scale, Y_Scale))));
         end if;
      end;
      if Follow_Scale (Handle) then
         null;  --  the first frame is drawn at it in any case
      end if;
      Glfw.Windows.Enable_Callback (As_Window (Handle), Glfw.Windows.Callbacks.Refresh);
      Glfw.Windows.Enable_Callback (As_Window (Handle), Glfw.Windows.Callbacks.Char);
      Glfw.Windows.Enable_Callback (As_Window (Handle), Glfw.Windows.Callbacks.Key);
      Glfw.Windows.Enable_Callback (As_Window (Handle), Glfw.Windows.Callbacks.Mouse_Button);
      Glfw.Windows.Enable_Callback (As_Window (Handle), Glfw.Windows.Callbacks.Mouse_Position);
      Glfw.Windows.Enable_Callback (As_Window (Handle), Glfw.Windows.Callbacks.Mouse_Scroll);
      Glfw.Windows.Enable_Callback (As_Window (Handle), Glfw.Windows.Callbacks.Mouse_Enter);
      Glfw.Windows.Show (As_Window (Handle));

      loop
         Handle.Waiting := True;
         Guikit.Vulkan.Wait_For_Events (0.016);
         Guikit.Vulkan.Poll_Events;
         Handle.Waiting := False;

         --  The window's own close button: with unsaved changes the first
         --  press only warns.
         if Glfw.Windows.Should_Close (As_Window (Handle)) then
            exit when Files.Diff_Frames.Close_Requested (Handle.View);
            Glfw.Windows.Set_Should_Close (As_Window (Handle), False);
            Handle.Mark_Dirty;
         end if;

         declare
            Item  : Guikit.Input.Pending.Event;
            Taken : Boolean;
         begin
            loop
               Handle.Take (Item, Taken);
               exit when not Taken;
               case Item.Kind is
                  when Guikit.Input.Pending.Character_Input =>
                     if not Handle.View.Menu_Open then
                        Files.Diff_Frames.Type_Text
                          (Handle.View, Current_Layout (Handle), Guikit.Utf8.Encode (Item.Code));
                     end if;
                  when Guikit.Input.Pending.Key_Input =>
                     if Key_Closes
                          (Handle,
                           Glfw.Input.Keys.Codes.To_Key_Code (Item.Key),
                           Glfw.Input.Keys.Codes.To_Modifiers (Item.Modifiers))
                     then
                        Closing := True;
                     end if;
                  when Guikit.Input.Pending.Button_Input =>
                     if Item.Button = Glfw.Input.Mouse.Left_Button then
                        declare
                           At_X : constant Integer :=
                             To_Frame (Handle, Integer (Glfw.Input.Mouse.Coordinate'Truncation (Item.X)));
                           At_Y : constant Integer :=
                             To_Frame (Handle, Integer (Glfw.Input.Mouse.Coordinate'Truncation (Item.Y)));
                        begin
                           if Item.Pressed then
                              Handle.Pointer.Press_X := At_X;
                              Handle.Pointer.Press_Y := At_Y;
                              Files.Diff_Frames.Click
                                (Handle.View, Current_Layout (Handle), At_X, At_Y,
                                 Clicks => Next_Click (Handle, At_X, At_Y),
                                 Extend =>
                                   Glfw.Input.Keys.Codes.To_Modifiers (Item.Modifiers) (Guikit.Input.Shift_Key));
                           else
                              Handle.Pointer.Press_X := -1;
                              Handle.Pointer.Press_Y := -1;
                              Files.Diff_Frames.Drag_To (Handle.View, Current_Layout (Handle), At_X, At_Y);
                              Files.Diff_Frames.End_Drag (Handle.View);
                           end if;
                        end;
                     elsif Item.Button = Glfw.Input.Mouse.Right_Button and then Item.Pressed then
                        Files.Diff_Frames.Right_Click
                          (Handle.View, Current_Layout (Handle),
                           To_Frame (Handle, Integer (Glfw.Input.Mouse.Coordinate'Truncation (Item.X))),
                           To_Frame (Handle, Integer (Glfw.Input.Mouse.Coordinate'Truncation (Item.Y))));
                     end if;
                  when Guikit.Input.Pending.Scroll_Input =>
                     Files.Diff_Frames.Turn_Wheel (Handle.View, Current_Layout (Handle), -3 * Item.Notches);
               end case;
            end loop;
         end;
         exit when Closing;

         if Handle.View.Copy_Wanted then
            Handle.View.Copy_Wanted := False;
            Glfw.Windows.Clipboard.Set
              (As_Window (Handle),
               Files.Diff_Frames.Selected_Text (Handle.View, Files.Controller.Clipboard_Text.Line_Break));
         end if;

         if Ada.Strings.Unbounded.Length (Handle.View.Copied) > 0 then
            Glfw.Windows.Clipboard.Set (As_Window (Handle), Ada.Strings.Unbounded.To_String (Handle.View.Copied));
            Handle.View.Copied := Ada.Strings.Unbounded.Null_Unbounded_String;
         end if;

         --  Both -1: the pointer left the window, and where to is not known.
         if (Handle.View.Dragging or else Handle.View.Selecting or else Handle.View.Search_Drag
                  or else Handle.View.Helper.Selecting or else Handle.View.Helper.Scrolling)
           and then (Handle.Mouse_X /= -1 or else Handle.Mouse_Y /= -1)
         then
            declare
               Layout : constant Files.Diff_Frames.Frame_Layout := Current_Layout (Handle);
               At_X   : constant Integer := To_Frame (Handle, Handle.Mouse_X);
               At_Y   : constant Integer := To_Frame (Handle, Handle.Mouse_Y);
            begin
               --  A pointer that has not moved leaves a word or a line a
               --  double click chose as it is.
               if Handle.View.Dragging or else At_X /= Handle.Click_X or else At_Y /= Handle.Click_Y then
                  Files.Diff_Frames.Drag_To (Handle.View, Layout, At_X, At_Y);
               end if;
               if Files.Timing.Elapsed (Ada.Real_Time.Clock, Handle.Scrolled_At, Scroll_Pace)
                 and then Files.Diff_Frames.Auto_Scroll (Handle.View, Layout, At_X, At_Y)
               then
                  Handle.Scrolled_At := Ada.Real_Time.Clock;
                  Handle.Mark_Dirty;
               end if;
            end;
         end if;

         if Follow_Scale (Handle) then
            Handle.Mark_Dirty;
         end if;
         declare
            Frame_W, Frame_H : Glfw.Size;
         begin
            Glfw.Windows.Get_Framebuffer_Size (As_Window (Handle), Frame_W, Frame_H);
            if Natural (Frame_W) /= Last_W or else Natural (Frame_H) /= Last_H then
               Last_W := Natural (Frame_W);
               Last_H := Natural (Frame_H);
               --  A smaller window may leave the view scrolled past its end.
               Files.Diff_Frames.Scroll_By (Handle.View, Current_Layout (Handle), 0);
               Handle.Mark_Dirty;
            end if;
         end;
         declare
            Rested : constant Boolean := Has_Rested (Handle);
         begin
            if Rested /= Handle.Pointer.Rested then
               Handle.Pointer.Rested := Rested;
               Handle.Mark_Dirty;
            end if;
         end;
         if Handle.Dirty then
            --  Keep presenting for a short spell after a change, on the
            --  compositor's frame clock; an idle window presents nothing.
            Present_Grace := 24;
            Handle.Clear_Dirty;
         end if;
         if Present_Grace > 0 then
            Draw_Frame (Handle);
            Present_Grace := Present_Grace - 1;
         end if;
      end loop;

      Guikit.Vulkan.Shutdown (Handle.Draw.Vulkan);
      Glfw.Shutdown;
   end Run;

   function Run_If_Requested return Boolean is
   begin
      if Ada.Command_Line.Argument_Count /= 3 or else Ada.Command_Line.Argument (1) /= Files.Diffing.Window_Option
      then
         return False;
      end if;
      Run (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
      return True;
   end Run_If_Requested;

end Files.Application.Diff_Window;

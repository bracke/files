with Ada.Calendar;
with Guikit.Mirroring;
with Files.Controller;
with Files.Model.Jobs;

separate (Files.Application.Windows)
package body Panes is

   --  A pane holder as it starts: no pane.
   function No_Pane return Pane_Holder is
   begin
      return Result : Pane_Holder do
         null;
      end return;
   end No_Pane;

   --  How often the other pane looks for changes on disk.
   Refresh_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (500);

   --  How often its frame follows the progress of a job it runs.
   Progress_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (100);

   function Place_Of (Runtime : Runtime_Window; Frame_W, Window_W : Natural) return Place is
      Gap     : constant Natural := Natural'Max (1, Natural (Runtime.Pixel_Ratio));
      Left_W  : constant Natural := (if Frame_W > Gap then (Frame_W - Gap) / 2 else 0);
      Right_X : constant Natural := Natural'Min (Frame_W, Left_W + Gap);
      Right_W : constant Natural := Frame_W - Right_X;

      function To_Window (Pixels : Natural) return Natural is
        (if Frame_W = 0 then 0 else Natural (Long_Long_Integer (Pixels) * Long_Long_Integer (Window_W)
                                              / Long_Long_Integer (Frame_W)));
   begin
      if not Runtime.Split then
         return (Frame_X => 0, Frame_W => Frame_W, Window_X => 0, Window_W => Window_W, others => 0);
      elsif Runtime.Right_Active then
         return
           (Frame_X       => Right_X, Frame_W => Right_W, Window_X => To_Window (Right_X),
            Window_W      => To_Window (Right_W), Other_Frame_X => 0, Other_Frame_W => Left_W,
            Other_Window_X => 0, Other_Window_W => To_Window (Left_W));
      else
         return
           (Frame_X       => 0, Frame_W => Left_W, Window_X => 0, Window_W => To_Window (Left_W),
            Other_Frame_X => Right_X, Other_Frame_W => Right_W, Other_Window_X => To_Window (Right_X),
            Other_Window_W => To_Window (Right_W));
      end if;
   end Place_Of;

   function Now_Place (Runtime : Runtime_Window) return Place is
      Window_W, Window_H, Frame_W, Frame_H : Glfw.Size := 0;
   begin
      if Runtime.Handle /= null then
         Glfw.Windows.Get_Size (As_Window (Runtime.Handle), Window_W, Window_H);
         Glfw.Windows.Get_Framebuffer_Size (As_Window (Runtime.Handle), Frame_W, Frame_H);
      end if;
      return Place_Of (Runtime, Natural (Frame_W), Natural (Window_W));
   end Now_Place;

   function Window_X (Runtime : Runtime_Window) return Glfw.Input.Mouse.Coordinate is
     (if Runtime.Split then Glfw.Input.Mouse.Coordinate (Now_Place (Runtime).Window_X) else 0.0);

   function Under_Other (Runtime : Runtime_Window; X : Glfw.Input.Mouse.Coordinate) return Boolean is
   begin
      if not Runtime.Split then
         return False;
      end if;
      declare
         Pane : constant Place := Now_Place (Runtime);
         Left : constant Glfw.Input.Mouse.Coordinate := Glfw.Input.Mouse.Coordinate (Pane.Other_Window_X);
      begin
         return X >= Left and then X < Left + Glfw.Input.Mouse.Coordinate (Pane.Other_Window_W);
      end;
   end Under_Other;

   procedure Switch (Runtime : in out Runtime_Window) is
      Shown_Model        : constant Files.Model.Window_Model := Runtime.Model;
      Shown_Tabs         : constant Model_Vectors.Vector := Runtime.Tabs;
      Shown_Tab_Settings : constant Settings_Vectors.Vector := Runtime.Tab_Settings;
      Shown_Active       : constant Positive := Runtime.Active_Tab;
      Shown_Bar          : constant Tab_Scroll := Runtime.Tab_Bar;
      Shown_View         : constant Files.Application.Snapshot_Slots.View_Slots := Runtime.View;
      Shown_Rows         : constant Files.Rendering.Row_Text_Cache := Runtime.Row_Texts;
      Seen               : Files.Settings.Settings_Model := Runtime.Other.Settings;
   begin
      if not Runtime.Split then
         return;
      end if;
      Runtime.Model := Runtime.Other.Model;
      Runtime.Tabs := Runtime.Other.Tabs;
      Runtime.Tab_Settings := Runtime.Other.Tab_Settings;
      Runtime.Active_Tab := Runtime.Other.Active_Tab;
      Runtime.Tab_Bar := Runtime.Other.Tab_Bar;
      Runtime.View := Runtime.Other.View;
      Runtime.Row_Texts := Runtime.Other.Row_Texts;
      Runtime.Other.Model := Shown_Model;
      Files.Controller.Carry_Full_Screen (From => Runtime.Other.Model, To => Runtime.Model);
      Runtime.Other.Settings := Runtime.Settings;
      Runtime.Other.Tabs := Shown_Tabs;
      Runtime.Other.Tab_Settings := Shown_Tab_Settings;
      Runtime.Other.Active_Tab := Shown_Active;
      Runtime.Other.Tab_Bar := Shown_Bar;
      Runtime.Other.View := Shown_View;
      Runtime.Other.Row_Texts := Shown_Rows;
      Runtime.Other.Frame_Valid := False;
      Runtime.Right_Active := not Runtime.Right_Active;
      Files.Controller.Adopt_Shared_Settings (Runtime.Model, Seen, Runtime.Settings);
      Runtime.Synced_Settings_Revision := Files.Model.Settings_Revision (Runtime.Model);
      Forget_Shown_State (Runtime);
   end Switch;

   procedure End_Other (Runtime : in out Runtime_Window) is
   begin
      if not Runtime.Split then
         return;
      end if;
      Files.Controller.End_Window
        (Runtime.Other.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Width => 0, Height => 0);
      for Index in Runtime.Other.Tabs.First_Index .. Runtime.Other.Tabs.Last_Index loop
         if Index /= Runtime.Other.Active_Tab then
            Files.Controller.End_Window
              (Runtime.Other.Tabs (Index), Runtime.Settings, To_String (Runtime.Settings_Path),
               Width => 0, Height => 0);
         end if;
      end loop;
      Runtime.Other := No_Pane;
      Runtime.Split := False;
      Runtime.Right_Active := False;
   end End_Other;

   procedure Toggle (Runtime : in out Runtime_Window; At_Path : String := "") is
   begin
      if Runtime.Split then
         End_Other (Runtime);
         Files.Controller.Note_Other_Pane (Runtime.Model, False, "");
      else
         declare
            Window : Files.Application.Startup_Window;
            Opened : Boolean;
         begin
            Files.Application.Open_Folder_Window
              (Window, Runtime.Settings, (if At_Path = "" then Files.Model.Current_Path (Runtime.Model) else At_Path),
               Opened);
            if not Opened then
               return;
            end if;
            Files.Controller.Open_Window (Window.Model);
            Runtime.Other := No_Pane;
            Runtime.Other.Model := Window.Model;
            Runtime.Other.Settings := Runtime.Settings;
            Runtime.Split := True;
            Runtime.Right_Active := False;
         end;
      end if;
      Forget_Shown_State (Runtime);
   end Toggle;

   procedure Mirror (Frame : in out Files.Rendering.Frame_Commands) is
      W : constant Natural := Frame.Layout.Width;
   begin
      Guikit.Mirroring.Mirror (Frame.Rectangles, W);
      Guikit.Mirroring.Mirror (Frame.Triangles, W);
      Guikit.Mirroring.Mirror (Frame.Text, W);
      Guikit.Mirroring.Mirror (Frame.Icons, W);
      Guikit.Mirroring.Mirror (Frame.Overlay_Rectangles, W);
      Guikit.Mirroring.Mirror (Frame.Overlay_Text, W);
      Guikit.Mirroring.Mirror (Frame.Tooltips, W);
      Guikit.Mirroring.Mirror (Frame.Accessibility, W);
      Guikit.Mirroring.Mirror (Frame.Layout);
   end Mirror;

   procedure Tend (Runtime : in out Runtime_Window; Width, Height : Natural; Changed : out Boolean) is
      use type Files.Settings.Settings_Model;
      use type Guikit.Draw.Theme_Kind;
      Other : Pane_Holder renames Runtime.Other;
      Pane  : constant Place := Place_Of (Runtime, Width, 0);
      Now   : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
   begin
      Changed := False;
      if not Runtime.Split then
         return;
      end if;
      --  Changed settings reach this pane as they reach another window.
      if Other.Settings /= Runtime.Settings then
         Files.Controller.Adopt_Shared_Settings (Other.Model, Other.Settings, Runtime.Settings);
         Other.Frame_Valid := False;
      end if;
      Files.Controller.Note_Other_Pane (Runtime.Model, True, Files.Model.Current_Path (Other.Model));
      Files.Controller.Note_Other_Pane (Other.Model, True, Files.Model.Current_Path (Runtime.Model));
      if Now >= Other.Last_Refresh + Refresh_Interval then
         Other.Last_Refresh := Now;
         Files.Controller.Reread_If_Changed (Other.Model, Runtime.Settings);
      end if;
      if not Other.Frame_Valid
        or else Other.Drawn_Revision /= Files.Model.Revision (Other.Model)
        or else (Files.Model.Jobs.Foreground_Job_Is_Active (Other.Model)
                 and then Now >= Other.Drawn_At + Progress_Interval)
        or else Other.Frame.Layout.Width /= Pane.Other_Frame_W
        or else Other.Frame.Layout.Height /= Height
        or else Other.Frame.Theme_Palette /= Runtime.Cached_Frame.Theme_Palette
      then
         Files.Controller.Sync_Grouping (Other.Model, Runtime.Settings);
         Files.Application.Snapshot_Slots.Refresh
           (Other.View, Other.Model, Runtime.Settings, Now, Ada.Calendar.Clock);
         Other.Frame :=
           Files.Rendering.Build_Frame_Commands
             (Snapshot    => Other.View.Snapshots (Other.View.Current_Slot),
              Build       => Other.View.Slot_Contents (Other.View.Current_Slot),
              Row_Texts   => Other.Row_Texts,
              Width       => Pane.Other_Frame_W,
              Height      => Height,
              Line_Height => Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size),
              Pointer     => Files.Rendering.No_Pointer);
         if Guikit.Mirroring.Mirrored_Layout then
            Mirror (Other.Frame);
         end if;
         Other.Drawn_Revision := Files.Model.Revision (Other.Model);
         Other.Drawn_At := Now;
         Other.Frame_Valid := True;
         Changed := True;
      end if;
   end Tend;

   procedure Shift (Frame : in out Files.Rendering.Frame_Commands; By : Natural) is
      Moved : constant Float := Float (By);
   begin
      for Item of Frame.Rectangles loop
         Item.X := Item.X + By;
      end loop;
      for Item of Frame.Triangles loop
         Item.X1 := Item.X1 + Moved;
         Item.X2 := Item.X2 + Moved;
         Item.X3 := Item.X3 + Moved;
      end loop;
      for Item of Frame.Text loop
         Item.X := Item.X + By;
      end loop;
      for Item of Frame.Icons loop
         Item.X := Item.X + By;
      end loop;
      for Item of Frame.Overlay_Rectangles loop
         Item.X := Item.X + By;
      end loop;
      for Item of Frame.Overlay_Text loop
         Item.X := Item.X + By;
      end loop;
      for Item of Frame.Tooltips loop
         Item.X := Item.X + By;
      end loop;
      for Item of Frame.Accessibility loop
         Item.X := Item.X + By;
      end loop;
   end Shift;

   function Composite
     (Runtime : Runtime_Window; Active : Files.Rendering.Frame_Commands; Width, Height : Natural)
      return Files.Rendering.Frame_Commands
   is
      Pane   : constant Place := Place_Of (Runtime, Width, 0);
      Result : Files.Rendering.Frame_Commands := Active;
      Other  : Files.Rendering.Frame_Commands := Runtime.Other.Frame;
      Marker : constant Natural := Natural'Max (2, 2 * Natural (Runtime.Pixel_Ratio));
      Gap_X  : constant Natural := Natural'Min (Pane.Frame_X + Pane.Frame_W, Pane.Other_Frame_X + Pane.Other_Frame_W);
   begin
      Shift (Result, Pane.Frame_X);
      Shift (Other, Pane.Other_Frame_X);
      Result.Rectangles.Append_Vector (Other.Rectangles);
      Result.Triangles.Append_Vector (Other.Triangles);
      Result.Text.Append_Vector (Other.Text);
      Result.Icons.Append_Vector (Other.Icons);
      Result.Accessibility.Append_Vector (Other.Accessibility);
      --  The line between the panes, and a bar along the active one's top.
      Result.Rectangles.Append
        (Guikit.Draw.Rectangle_Command'(X      => Gap_X,
          Y      => 0,
          Width  => Natural'Max (1, Width - Pane.Frame_W - Pane.Other_Frame_W),
          Height => Height,
          Color  => Guikit.Draw.Border_Color));
      Result.Overlay_Rectangles.Append
        (Guikit.Draw.Rectangle_Command'
           (X => Pane.Frame_X, Y => 0, Width => Pane.Frame_W, Height => Marker, Color => Guikit.Draw.Selection_Color));
      Result.Layout.Width := Width;
      Result.Layout.Height := Height;
      return Result;
   end Composite;

end Panes;

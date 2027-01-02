with Files.Rendering.Overlay_Glyphs;
with Files.Sound_Types;
separate (Files.Rendering.Build_Frame_Commands.Draw_Popups.Draw_Quick_Look)
   --  A music file's sound bar: play or pause, how far it has got, where in
   --  it that is, how long it is, and the volume.
   procedure Draw_Sound_Bar is
      Bar    : Sound_Bar_Layout renames QL.Sound_Bar;
      Sound  : Sound_Bar_Snapshot renames Look.Sound;
      --  Moving in it takes a length.
      Seeks  : constant Boolean := Sound.Can_Play and then Sound.Length > 0;
      Times  : constant String :=
        Files.Rendering.Labels.Play_Time (Sound.Position)
        & (if Seeks then " / " & Files.Rendering.Labels.Play_Time (Sound.Length) else "");

      procedure Draw_Time (Box : Preview_Button_Box; Milliseconds : Natural; At_Right : Boolean) is
         Text   : constant String := Files.Rendering.Labels.Play_Time (Milliseconds);
         Text_W : constant Natural :=
           Natural'Min
             (Box.Width, Guikit.Layout.Label_Pixel_Width (Text, Guikit.Layout.Caret_Advance_Width (Line_Height)));
      begin
         if Box.Width > 0 then
            Add_Overlay_Text
              ((if At_Right then Box.X + Box.Width - Text_W else Box.X),
               Box.Y + Centered (Box.Height, Line_Height), Text_W, Line_Height,
               To_Unbounded_String (Text), Text_Color, Fit => True);
         end if;
      end Draw_Time;

      --  As the zoom's slider looks.
      procedure Draw_Slider (Box : Preview_Button_Box; Value, Most : Natural; Live : Boolean) is
         Track_X, Track_W, Knob_X : Natural;
         Track_H : constant Positive := Positive'Max (2, Guikit.Layout.Scaled (4, Line_Height));
         Knob_W  : constant Positive := Positive'Max (4, Guikit.Layout.Scaled (6, Line_Height));
         Knob_H  : constant Natural := Natural'Min (Box.Height, (Line_Height * 2) / 3);
      begin
         Slider_Track (Box, Line_Height, Value, Most, Track_X, Track_W, Knob_X);
         if Track_W = 0 then
            return;
         end if;
         Add_Overlay_Rect
           (Track_X, Box.Y + Centered (Box.Height, Track_H), Track_W, Track_H, Border_Color);
         if Live then
            Add_Overlay_Rect
              (Track_X, Box.Y + Centered (Box.Height, Track_H), Knob_X - Track_X, Track_H, Selection_Color);
            Add_Overlay_Rect
              (Natural'Max (0, Knob_X - Knob_W / 2), Box.Y + Centered (Box.Height, Knob_H), Knob_W, Knob_H,
               Selection_Color);
         end if;
      end Draw_Slider;
   begin
      if Bar.Box.Height = 0 or else Bar.Box.Width = 0 then
         return;
      end if;
      Add_Overlay_Rect (Bar.Box.X, Bar.Box.Y, Bar.Box.Width, Bar.Box.Height, Toolbar_Color);
      Add_Overlay_Rect (Bar.Box.X, Bar.Box.Y, Bar.Box.Width, 1, Border_Color);
      Draw_Toolbar_Button
        (Command  => Files.Commands.Toggle_Preview_Playback_Command,
         X        => Bar.Play.X,
         Y        => Bar.Play.Y,
         Button_W => Bar.Play.Width,
         Button_H => Bar.Play.Height,
         Enabled  => Sound.Can_Play,
         Overlay  => True,
         Name_Key => (if Sound.Playing then "quick_look.sound.pause" else "quick_look.sound.play"));
      if Bar.Switch.Width > 0 then
         Draw_Toolbar_Button
           (Command  =>
              (if Sound.Switch in Files.Sound_Types.Play_On_Switch then Files.Commands.Toggle_Play_On_Command
               else Files.Commands.Toggle_Subtitles_Command),
            X        => Bar.Switch.X,
            Y        => Bar.Switch.Y,
            Button_W => Bar.Switch.Width,
            Button_H => Bar.Switch.Height,
            On       => Sound.Switch_On,
            Overlay  => True);
      end if;
      Draw_Toolbar_Button
        (Command  => Files.Commands.Cycle_Song_Repeat_Command,
         X        => Bar.Repeat.X,
         Y        => Bar.Repeat.Y,
         Button_W => Bar.Repeat.Width,
         Button_H => Bar.Repeat.Height,
         On       => Sound.Repeats not in Files.Sound_Types.No_Repeat,
         Overlay  => True,
         Name_Key =>
           (case Sound.Repeats is
               when Files.Sound_Types.No_Repeat     => "quick_look.sound.repeat_none",
               when Files.Sound_Types.Repeat_Folder => "quick_look.sound.repeat_folder",
               when Files.Sound_Types.Repeat_Song   => "quick_look.sound.repeat_song"));
      Draw_Toolbar_Button
        (Command  => Files.Commands.Toggle_Shuffle_Command,
         X        => Bar.Shuffle.X,
         Y        => Bar.Shuffle.Y,
         Button_W => Bar.Shuffle.Width,
         Button_H => Bar.Shuffle.Height,
         On       => Sound.Shuffles,
         Overlay  => True);
      if Length (Sound.Message) > 0 then
         --  In place of the times and the position.
         declare
            Text_X : constant Natural := (if Bar.Elapsed.Width > 0 then Bar.Elapsed.X else Bar.Position.X);
            Text_W : constant Natural :=
              (if Bar.Total.Width > 0 then Bar.Total.X + Bar.Total.Width - Text_X else Bar.Position.Width);
         begin
            Add_Overlay_Text
              (Text_X, Bar.Play.Y + Centered (Bar.Play.Height, Line_Height), Text_W, Line_Height,
               Sound.Message, Muted_Text_Color, Fit => True);
            Add_Accessibility_Node
              (Role_Static_Text, Text_X, Bar.Play.Y, Text_W, Bar.Play.Height, Sound.Message);
         end;
      else
         Draw_Time (Bar.Elapsed, Sound.Position, At_Right => True);
         Draw_Slider (Bar.Position, Sound.Position, Sound.Length, Seeks);
         if Seeks then
            Draw_Time (Bar.Total, Sound.Length, At_Right => False);
         end if;
         if Bar.Position.Width > 0 then
            Add_Tooltip
              (Bar.Position.X, Bar.Position.Y, Bar.Position.Width, Bar.Position.Height, "quick_look.sound.position");
            Add_Accessibility_Node
              (Role_Progress_Bar, Bar.Position.X, Bar.Position.Y, Bar.Position.Width, Bar.Position.Height,
               Localized ("quick_look.sound.position"), To_Unbounded_String (Times), Enabled => Seeks);
         end if;
      end if;
      if Bar.Volume.Width > 0 then
         Result.Icons.Append
           (Files.Rendering.Overlay_Glyphs.Overlay_Glyph
              ("toolbar-volume", Bar.Volume_Icon.X, Bar.Volume_Icon.Y, Bar.Volume_Icon.Width,
               Enabled => True, Icon_Theme => Snapshot.Icon_Theme, Theme => Snapshot.Theme_Palette));
         Draw_Slider (Bar.Volume, Sound.Volume, Files.Sound_Types.Full_Volume, Live => True);
         Add_Tooltip
           (Bar.Volume.X, Bar.Volume.Y, Bar.Volume.Width, Bar.Volume.Height, "quick_look.sound.volume");
         Add_Accessibility_Node
           (Role_Progress_Bar, Bar.Volume.X, Bar.Volume.Y, Bar.Volume.Width, Bar.Volume.Height,
            Localized ("quick_look.sound.volume"),
            To_Unbounded_String (Digits_Text (Sound.Volume) & " %"));
      end if;
   end Draw_Sound_Bar;

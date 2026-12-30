with Files.Rendering.Overlay_Glyphs;
with Guikit.Mirroring;
with Files.Rendering.Hit;
with Files.Overlays;
with Files.Rendering.Layouts;
separate (Files.Application.Windows.Render_Window)
   procedure Build_Overlays is
      Line_Height : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
      --  The frame Refresh_Cached_Frame just built for this size and snapshot.
      Layout      : Files.Rendering.Layout_Metrics renames Runtime.Cached_Frame.Layout;
      Pointer     : Files.Rendering.Pointer_State renames Overlay_Pointer;
      Pane        : constant Guikit.Layout.Settings_Pane_Layout :=
        Files.Rendering.Layouts.Settings_Pane_Region (Layout, Line_Height);

      Helper      : constant Guikit.Layout.Settings_Pane_Layout :=
        Files.Rendering.Layouts.Regexp_Helper_Region (Layout, Line_Height);

      --  What an overlay drawn in a region, with or without the pointer's
      --  hover, is built from in this pass. The pointer counts only over the
      --  region: elsewhere it hovers nothing the overlay draws.
      function Inputs_For
        (X, Y, Region_W, Region_H : Natural;
         Focused                  : Boolean;
         Hover                    : Boolean)
         return Overlay_Inputs
      is
         Over : constant Boolean :=
           Hover and then Pointer.Has_Hover
           and then Files.Rendering.Hit.Contains (Pointer.Hover_X, Pointer.Hover_Y, X, Y, Region_W, Region_H);
      begin
         return
           (Model_Revision    => Files.Model.Revision (Runtime.Model),
            Overlay_Revision  => Files.Model.Overlay_Revision (Runtime.Model),
            Settings_Revision => Files.Model.Settings_Revision (Runtime.Model),
            Region            =>
              (X           => X,
               Y           => Y,
               Width       => Region_W,
               Height      => Region_H,
               Clip_Width  => Natural (Width),
               Clip_Height => Natural (Height),
               Line_Height => Line_Height),
            Focused           => Focused,
            Hover_X           => (if Over then Integer (Pointer.Hover_X) else -1),
            Hover_Y           => (if Over then Integer (Pointer.Hover_Y) else -1),
            Tooltip_Ready     => Over and then Pointer.Tooltip_Ready);
      end Inputs_For;

      --  Keep an overlay's commands while it is shown and what they are built
      --  from stands, build them when it moved or the overlay was hidden,
      --  and drop them when it is hidden. Building or dropping them is a
      --  change the present gate looks at (Overlay_Changed).
      procedure Refresh
        (Overlay : in out Overlay_Commands;
         Built   : in out Boolean;
         From    : in out Overlay_Inputs;
         Shown   : Boolean;
         Inputs  : Overlay_Inputs;
         Build   : not null access procedure (Inputs : Overlay_Inputs; Into : in out Overlay_Commands)) is
      begin
         Overlay.Shown := Shown;
         if Shown then
            if not Built or else Inputs /= From then
               Build (Inputs, Overlay);
               From := Inputs;
               Built := True;
               Overlay_Changed := True;
            end if;
         elsif Built then
            Overlay := (others => <>);
            Built := False;
            Overlay_Changed := True;
         end if;
      end Refresh;

      procedure Build_Palette (Inputs : Overlay_Inputs; Into : in out Overlay_Commands) is
      begin
         Files.Overlays.Build_Palette_Frame
           (Model         => Runtime.Model,
            Region        => Inputs.Region,
            Focused       => Inputs.Focused,
            Rectangles    => Into.Rectangles,
            Text          => Into.Text,
            Icons         => Into.Icons,
            Accessibility => Into.Accessibility);
      end Build_Palette;

      procedure Build_Settings (Inputs : Overlay_Inputs; Into : in out Overlay_Commands) is
      begin
         Files.Overlays.Build_Settings_Frame
           (Model         => Runtime.Model,
            Region        => Inputs.Region,
            Focused       => Inputs.Focused,
            Hover_X       => Inputs.Hover_X,
            Hover_Y       => Inputs.Hover_Y,
            Tooltip_Ready => Inputs.Tooltip_Ready,
            Rectangles    => Into.Rectangles,
            Text          => Into.Text,
            Accessibility => Into.Accessibility);
         Into.Icons.Clear;
         for Glyph of Files.Model.Settings_Pane.Placed_Glyphs (Runtime.Model) loop
            if Glyph.Size > 0 then
               declare
                  Id     : constant String := To_String (Glyph.Id);
                  --  A picture is not flipped with a mirrored window, where
                  --  back points the other way.
                  Turned : constant String :=
                    (if not Guikit.Mirroring.Mirrored_Layout then Id
                     elsif Id = "toolbar-back" then "toolbar-forward"
                     elsif Id = "toolbar-forward" then "toolbar-back"
                     else Id);
               begin
                  Into.Icons.Append
                    (Files.Rendering.Overlay_Glyphs.Overlay_Glyph
                       (Turned, Glyph.X, Glyph.Y, Glyph.Size, Glyph.Enabled,
                        Runtime.View.Snapshots (Runtime.View.Drawn_Slot).Icon_Theme,
                        Runtime.Cached_Frame.Theme_Palette));
               end;
            end if;
         end loop;
      end Build_Settings;

      procedure Build_Regexp (Inputs : Overlay_Inputs; Into : in out Overlay_Commands) is
      begin
         Files.Overlays.Build_Regexp_Frame
           (Model         => Runtime.Model,
            Region        => Inputs.Region,
            Focused       => Inputs.Focused,
            Hover_X       => Inputs.Hover_X,
            Hover_Y       => Inputs.Hover_Y,
            Rectangles    => Into.Rectangles,
            Text          => Into.Text,
            Accessibility => Into.Accessibility);
      end Build_Regexp;
   begin
      --  Each overlay's commands stand until what they are built from moves;
      --  a hidden overlay is built afresh when it shows again.
      Refresh
        (Overlay => Palette,
         Built   => Runtime.Palette_Overlay_Built,
         From    => Runtime.Palette_Overlay_From,
         Shown   => Files.Model.Window_Overlay_Shown (Runtime.Model, Files.UI_Types.Command_Palette_Overlay),
         Inputs  =>
           Inputs_For
             (Layout.Command_X, Layout.Command_Y, Layout.Command_Width, Layout.Command_Height,
              Focused => Files.Model.Focus (Runtime.Model) = Files.UI_Types.Focus_Command_Palette,
              Hover   => False),
         Build   => Build_Palette'Access);
      Refresh
        (Overlay => Settings,
         Built   => Runtime.Settings_Overlay_Built,
         From    => Runtime.Settings_Overlay_From,
         Shown   => Files.Model.Window_Overlay_Shown (Runtime.Model, Files.UI_Types.Settings_Pane_Overlay),
         Inputs  =>
           Inputs_For
             (Pane.X, Pane.Y, Pane.Width, Pane.Height,
              Focused => Files.Model.Focus (Runtime.Model) = Files.UI_Types.Focus_Settings_Input,
              Hover   => True),
         Build   => Build_Settings'Access);
      Refresh
        (Overlay => Regexp,
         Built   => Runtime.Regexp_Overlay_Built,
         From    => Runtime.Regexp_Overlay_From,
         Shown   => Files.Model.Window_Overlay_Shown (Runtime.Model, Files.UI_Types.Regexp_Helper_Overlay),
         Inputs  =>
           Inputs_For
             (Helper.X, Helper.Y, Helper.Width, Helper.Height,
              Focused => Files.Model.Focus (Runtime.Model) = Files.UI_Types.Focus_Regexp_Helper,
              Hover   => True),
         Build   => Build_Regexp'Access);
   end Build_Overlays;

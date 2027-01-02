with Files.Extracting;
with Files.Localization;
with Files.Application.Zoom_Ranges;
with Files.Fonts;
with Guikit.Startup_Report;
separate (Files.Application.Windows.Render_Window.Present_Frame)
   procedure Show (Frame : Files.Rendering.Frame_Commands) is
      Glyphs : Files.Rendering.Text.Text_Render_Result;
      --  The picture of the film previewed, in the place the frame has for it.
      function Film_Quad return Guikit.Draw.Image_Quad is
        (if Frame.Film.Width = 0 or else Runtime.Film.Shown.Width = 0 then Guikit.Vulkan.No_Dynamic_Image
         else (Pixels      => Runtime.Film.Shown.Pixels,
               Width       => Runtime.Film.Shown.Width,
               Height      => Runtime.Film.Shown.Height,
               Destination => Frame.Film,
               Clip        => Frame.Film));
      --  Split, the active pane's frame beside the other's.
      Whole  : constant Files.Rendering.Frame_Commands :=
        (if Runtime.Split then Panes.Composite (Runtime, Frame, Natural (Full_Width), Natural (Height))
         else Frame);
   begin
      --  The screen reader gets the frame as shown, overlays included -- the
      --  command palette and settings panel are merged in by the caller, not
      --  into the cached frame -- when it or an overlay changed. The host
      --  announces only what differs from its last tree.
      if Frame_Rebuilt or else Overlay_Changed then
         Guikit.Accessibility.Session.Publish
           (Guikit.Accessibility.Window_Id (Runtime.Key), Whole.Accessibility,
            Files.Application.Zoom_Ranges.Details_Of
              (Nodes     => Whole.Accessibility,
               Own_Nodes => Frame.Accessibility.Last_Index,
               Window    => Runtime.Key,
               View      => Files.Model.View_Mode_Of (Runtime.Model),
               Active    => Frame.Slider,
               Other     => (if Runtime.Split then Runtime.Other.Frame.Slider else (others => <>))));
      end if;
      --  A title change is a round trip to the window system.
      declare
         --  The settings' own window is titled as what it is, a preview's
         --  by the item it shows, one of a text files made by what that is.
         Title : constant Unbounded_String :=
           (if Snapshot.Settings_Window then To_Unbounded_String (Files.Localization.Text ("settings.title"))
            elsif Runtime.Text_Work /= Null_Unbounded_String
            then To_Unbounded_String
                   (Files.Localization.Text (Files.Extracting.Title_Key (To_String (Runtime.Text_Work))))
            elsif Snapshot.Preview_Window and then Snapshot.Quick_Look.Open then Snapshot.Quick_Look.Name
            else Snapshot.Current_Path);
      begin
         if Title /= Runtime.Shown_Title then
            Glfw.Windows.Set_Title (As_Window (Runtime.Handle), To_String (Title));
            Runtime.Shown_Title := Title;
         end if;
      end;

      Guikit.Vulkan.Ensure_Ready
        (Renderer => Runtime.Vulkan,
         Window   => As_Window (Runtime.Handle),
         Width    => Natural (Full_Width),
         Height   => Natural (Height));

      --  Loaded once per window (a pooled renderer per size, so this is cheap
      --  when another window already has the size); a failure is retried
      --  after a pause, not every frame.
      Files.Rendering.Text.Ensure_Loaded
        (Runtime.Text, Files.Fonts.Font_Path_For (Ada.Strings.Unbounded.To_String (Runtime.Font_Setting)),
         Runtime.Font_Pixel_Size, Ada.Real_Time.Clock);

      Guikit.Draw.Use_Syntax_Theme (Whole.Syntax_Theme);

      --  Without text (no font yet, a failed load) the frame is still drawn:
      --  a window with no labels, not a blank one. Unchanged text reuses its
      --  glyphs; the renderer uploads the atlas only when its version moved
      --  (or an earlier present failed).
      Glyphs := Files.Rendering.Text.Glyphs_For (Runtime.Text, Whole, Ada.Real_Time.Clock);
      declare
         Batch : constant Guikit.Vulkan.Submission_Batch :=
           Guikit.Vulkan.Build_Submission
             (Rectangles         => Whole.Rectangles,
              Triangles          => Whole.Triangles,
              Icons              => Whole.Icons,
              Overlay_Rectangles => Whole.Overlay_Rectangles,
              Layout             => Whole.Layout,
              Theme              => Whole.Theme_Palette,
              Text               => Glyphs,
              Dynamic            => Film_Quad);
      begin
         Runtime.Last_Glyph_Count := Natural (Glyphs.Glyphs.Length);
         Runtime.Last_Missing_Glyph_Count := Glyphs.Missing_Glyph_Count;
         Runtime.Last_Present_Status :=
           Guikit.Vulkan.Present_Frame
             (Renderer => Runtime.Vulkan,
              Batch    => Batch,
              Width    => Natural (Full_Width),
              Height   => Natural (Height));
         Guikit.Startup_Report.Frame (Runtime.Vulkan, Runtime.Last_Present_Status);

         --  Surfaced in the FILES_DIAGNOSTICS trace: a frame Vulkan did not
         --  present, and glyphs the fonts could not draw.
         if Runtime.Last_Present_Status /= Guikit.Vulkan.Vulkan_Presented then
            Runtime.Fallback_Frames := Runtime.Fallback_Frames + 1;
            Files.Diagnostics.Trace
              ("Files.Application.Windows",
               "fallback_frames=" & Natural'Image (Runtime.Fallback_Frames)
               & ",status=" & Guikit.Vulkan.Vulkan_Status'Image (Runtime.Last_Present_Status));
         else
            Files.Diagnostics.Trace
              ("Files.Application.Windows",
               "presented=" & Natural'Image (Guikit.Vulkan.Diagnostics (Runtime.Vulkan).Submitted_Frames)
               & ",missing_glyphs=" & Natural'Image (Runtime.Last_Missing_Glyph_Count));
         end if;
      end;
   end Show;

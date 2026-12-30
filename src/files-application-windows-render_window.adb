separate (Files.Application.Windows)
   procedure Render_Window
     (Runtime : in out Runtime_Window)
   is
      Width    : Glfw.Size := 0;
      Height   : Glfw.Size := 0;
      Window_W : Glfw.Size := 0;
      Window_H : Glfw.Size := 0;
      Cursor_X : Glfw.Input.Mouse.Coordinate := 0.0;
      Cursor_Y : Glfw.Input.Mouse.Coordinate := 0.0;
      Mouse_Down : Boolean := False;
      --  The whole framebuffer's width, where Width is the active pane's
      --  when the window is split, and the pane's left edge in window units.
      Full_Width : Glfw.Size := 0;
      Pane_Shift : Glfw.Input.Mouse.Coordinate := 0.0;
      --  Set when the cached frame is (re)built this render; drives the decision
      --  to re-present, so an idle frame whose commands are unchanged skips the
      --  glyph/vertex/submit/present work entirely.
      Frame_Rebuilt : Boolean := False;
      --  The overlays this render shows, and whether they differ from the
      --  ones last presented.
      Palette         : Overlay_Commands renames Runtime.Palette_Overlay;
      Settings        : Overlay_Commands renames Runtime.Settings_Overlay;
      Regexp          : Overlay_Commands renames Runtime.Regexp_Overlay;
      Overlay_Changed : Boolean := False;
      --  The pointer over the window as the overlays merged over the frame
      --  read it (set by Refresh_Cached_Frame): unlike the frame's, it is not
      --  masked while they are shown.
      Overlay_Pointer : Files.Rendering.Pointer_State := Files.Rendering.No_Pointer;

      --  Build the command palette's, the settings panel's or the regexp
      --  helper's commands, when
      --  shown, over the frame drawn now (their state lives in their
      --  components, not in the cached frame), and set Overlay_Changed when
      --  it built or dropped one.
      procedure Build_Overlays is separate;

      --  Read the framebuffer and window sizes (rescaling text when the pixel
      --  ratio or the shared font size moved) and the pointer, and carry the
      --  scrollbar, column and marquee drags along with it.
      procedure Read_Window_State is separate;

      --  Tell an open image preview the room its panel has, which a full-size
      --  image is cut to: before each frame, so the mouse alone and a resized
      --  window show it right too.
      procedure Fit_Preview is separate;

      --  Bring the snapshot up to date and rebuild the cached frame when it,
      --  or a non-model input it was drawn for, changed.
      procedure Refresh_Cached_Frame is separate;

      --  Put the cached frame, with any overlay merged in, on screen.
      procedure Present_Frame is separate;

      --  Hand an item drag that left the window to the host, for another program.
      procedure Hand_Drag_Out is separate;
   begin
      if not Is_Live (Runtime) then
         return;
      end if;

      Read_Window_State;

      --  Drive a long copy/move a few actions at a time so the UI stays
      --  responsive and the progress overlay animates. Small pastes have already
      --  finished (in Begin_Paste / Resolve_Paste_Conflict) and never get here.
      Files.Controller.Advance_Foreground_Job
        (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Steps => 8);

      --  A changed free-space reading or owner name bumps the model revision,
      --  so the snapshot below is rebuilt only when what it shows has moved.
      Files.Application.Window_Polls.Sample_Volume_Space (Runtime.Model);
      Files.Application.Window_Polls.Sample_Host (Runtime.Model);
      Files.Application.Window_Polls.Sample_Account_Names (Runtime.Model);

      --  The drag preview names the dragged item where the rows now hold it.
      Resolve_Drag_Source (Runtime);
      Hand_Drag_Out;
      Fit_Preview;
      Refresh_Cached_Frame;
      if Runtime.Split then
         declare
            Other_Changed : Boolean;
         begin
            Panes.Tend (Runtime, Natural (Full_Width), Natural (Height), Other_Changed);
            Frame_Rebuilt := Frame_Rebuilt or else Other_Changed;
         end;
      end if;

      --  Anything that changes what is on screen -- a rebuilt frame, an overlay
      --  that opened, closed or changed, or text still settling -- opens the grace window,
      --  so we keep presenting every frame through it and stay on the compositor's
      --  frame clock while the user is interacting.
      Build_Overlays;
      --  An overlay neither built nor dropped is the one last presented: only
      --  a rebuilt one is compared, which may have come out the same.
      if Overlay_Changed then
         Overlay_Changed := Palette /= Runtime.Last_Palette or else Settings /= Runtime.Last_Settings;
      end if;
      if Frame_Rebuilt
        or else Overlay_Changed
        or else Files.Rendering.Text.Retry_Due (Runtime.Text, Runtime.Font_Pixel_Size, Ada.Real_Time.Clock)
      then
         Runtime.Present_Grace := Present_Grace_Frames;
      end if;

      --  Present gate: once the grace window has elapsed (nothing has changed for
      --  a while), the identical frame is already on screen -- skip the whole
      --  submit/present path. That is the idle saving: the loop still wakes each
      --  timeout, but an unchanging view neither re-packs vertices nor presents.
      if Runtime.Presented_Once
        and then Runtime.Present_Grace = 0
        and then not Guikit.Vulkan.Readback_Enabled (Runtime.Vulkan)
      then
         return;
      end if;

      Present_Frame;
   end Render_Window;

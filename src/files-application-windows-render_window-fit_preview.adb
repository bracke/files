with Files.Model.Playback;
with Files.Model.Quick_Look;
with Files.Rendering.Layouts.Dialogs;
separate (Files.Application.Windows.Render_Window)
   procedure Fit_Preview is
      Reveals : constant Boolean := Files.Model.Quick_Look.Match_Is_Unrevealed (Runtime.Model);
   begin
      if not Reveals and then not Files.Model.Quick_Look.Shows_Image (Runtime.Model) then
         return;
      end if;
      Refresh_Snapshot (Runtime);
      declare
         Line   : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
         Layout : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout
             (Runtime.View.Snapshots (Runtime.View.Current_Slot), Natural (Width), Natural (Height), Line);
         Panel  : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
            (Layout, Line, Whole => Files.Model.Quick_Look.Is_Window (Runtime.Model),
             Sound => Files.Model.Playback.Is_Shown (Runtime.Model));
         Bar    : constant Natural := Files.Rendering.Layouts.Dialogs.Preview_Scrollbar_Width (Layout);
         Look   : Files.Rendering.Quick_Look_Snapshot renames
           Runtime.View.Snapshots (Runtime.View.Current_Slot).Quick_Look;
      begin
         if Reveals then
            Files.Controller.Reveal_Preview_Match
              (Runtime.Model,
               Row        => Files.Rendering.Layouts.Dialogs.Current_Match_Row (Look, Panel, Line),
               Page_Rows  => Files.Rendering.Layouts.Dialogs.Quick_Look_Text_Rows (Look, Panel, Line),
               Max_Scroll => Files.Rendering.Layouts.Dialogs.Quick_Look_Max_Scroll (Look, Panel, Line));
            return;
         end if;
         Files.Controller.Set_Preview_Box
           (Runtime.Model,
            Width  => Panel.Content_Width,
            Height => Natural'Max (0, Panel.Content_Height - Bar));
      end;
   end Fit_Preview;

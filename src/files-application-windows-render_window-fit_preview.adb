with Files.Model.Quick_Look;
with Files.Rendering.Layouts.Dialogs;
separate (Files.Application.Windows.Render_Window)
   procedure Fit_Preview is
   begin
      if not Files.Model.Quick_Look.Shows_Image (Runtime.Model) then
         return;
      end if;
      Refresh_Snapshot (Runtime);
      declare
         Line   : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
         Layout : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout
             (Runtime.View.Snapshots (Runtime.View.Current_Slot), Natural (Width), Natural (Height), Line);
         Panel  : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, Line);
         Bar    : constant Natural := Files.Rendering.Layouts.Dialogs.Preview_Scrollbar_Width (Layout);
      begin
         Files.Controller.Set_Preview_Box
           (Runtime.Model,
            Width  => Natural'Max (0, Panel.Content_Width - Bar),
            Height => Natural'Max (0, Panel.Content_Height - Bar));
      end;
   end Fit_Preview;

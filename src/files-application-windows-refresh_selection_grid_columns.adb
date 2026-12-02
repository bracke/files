separate (Files.Application.Windows)
procedure Refresh_Selection_Grid_Columns
  (Runtime : in out Runtime_Window)
is
   Window_W : Glfw.Size := 0;
   Window_H : Glfw.Size := 0;
   Frame_W  : Glfw.Size := 0;
   Frame_H  : Glfw.Size := 0;
begin
   if Runtime.Handle = null then
      return;
   end if;

   Glfw.Windows.Get_Size (As_Window (Runtime.Handle), Window_W, Window_H);
   Glfw.Windows.Get_Framebuffer_Size (As_Window (Runtime.Handle), Frame_W, Frame_H);

   declare
      procedure Apply (Snapshot : Files.Rendering.View_Snapshot) is
         Layout    : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout
             (Snapshot, Natural (Frame_W), Natural (Frame_H),
              Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size));
         Main_View : constant Files.Rendering.Layouts.Main_View_Layout :=
           Files.Rendering.Layouts.Calculate_Main_View_Layout
             (Snapshot, Layout, Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size));
      begin
         Files.Controller.Set_Grid_Metrics
           (Runtime.Model,
            Columns   => Main_View.Columns,
            Page_Rows =>
              Files.Rendering.Layouts.Main_View_Page_Rows
                (Snapshot, Layout, Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size)));
      end Apply;
   begin
      --  Runs before every key fire, auto-repeat included; the current
      --  snapshot is rebuilt only when the model or settings moved.
      Refresh_Snapshot (Runtime);
      Apply (Runtime.View.Snapshots (Runtime.View.Current_Slot));
   end;
end Refresh_Selection_Grid_Columns;

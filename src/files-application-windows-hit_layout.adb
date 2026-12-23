separate (Files.Application.Windows)
   function Hit_Layout
     (Runtime : in out Runtime_Window; Geometry : Window_Geometry) return Files.Rendering.Layout_Metrics
   is
      Slot : constant Snapshot_Slot := Hit_Slot (Runtime);
   begin
      return
        Files.Rendering.Layouts.Calculate_Layout
          (Runtime.View.Snapshots (Slot), Natural (Geometry.Frame_W), Natural (Geometry.Frame_H),
           Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size));
   end Hit_Layout;

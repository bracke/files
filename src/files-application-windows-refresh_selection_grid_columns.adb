with Files.Quick_Look;
with Files.Rendering.Layouts.Dialogs;
separate (Files.Application.Windows)
procedure Refresh_Selection_Grid_Columns
  (Runtime : in out Runtime_Window)
is
   Geometry : constant Window_Geometry := Geometry_Of (Runtime);
   Frame_W  : Glfw.Size renames Geometry.Frame_W;
   Frame_H  : Glfw.Size renames Geometry.Frame_H;
begin
   if Runtime.Handle = null then
      return;
   end if;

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
         --  An open image preview shows as much of a full-size image as
         --  its panel's content box holds.
         if Snapshot.Quick_Look.Open
           and then Files.Quick_Look."=" (Snapshot.Quick_Look.Kind, Files.Quick_Look.Image_Content)
         then
            declare
               Line  : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
               Panel : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
                 Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, Line);
               Bar   : constant Natural := Files.Rendering.Layouts.Dialogs.Preview_Scrollbar_Width (Layout);
            begin
               Files.Controller.Set_Preview_Box
                 (Runtime.Model,
                  Width  => Natural'Max (0, Panel.Content_Width - Bar),
                  Height => Natural'Max (0, Panel.Content_Height - Bar));
            end;
         end if;
         --  An open text preview's paging keys go by its panel.
         if Snapshot.Quick_Look.Open
           and then Files.Quick_Look."=" (Snapshot.Quick_Look.Kind, Files.Quick_Look.Text_Content)
         then
            declare
               Line  : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
               Panel : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
                 Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, Line);
            begin
               Files.Controller.Set_Quick_Look_Metrics
                 (Runtime.Model,
                  Max_Scroll =>
                    Files.Rendering.Layouts.Dialogs.Quick_Look_Max_Scroll (Snapshot.Quick_Look, Panel, Line),
                  Page_Rows  => Files.Rendering.Layouts.Dialogs.Quick_Look_Text_Rows (Panel, Line));
            end;
         end if;
      end Apply;
   begin
      --  Runs before every key fire, auto-repeat included; the current
      --  snapshot is rebuilt only when the model or settings moved.
      Refresh_Snapshot (Runtime);
      Apply (Runtime.View.Snapshots (Runtime.View.Current_Slot));
   end;
end Refresh_Selection_Grid_Columns;

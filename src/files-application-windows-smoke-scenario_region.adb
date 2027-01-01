with Files.Rendering.Layouts.Menus;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Layouts;
separate (Files.Application.Windows.Smoke)
   function Scenario_Region
     (Runtime  : Runtime_Window;
      Scenario : Live_Smoke_Scenario;
      Frame_W  : Natural;
      Frame_H  : Natural)
      return Region_Rect
   is
      Line_Height : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
      Snapshot    : constant Files.Rendering.View_Snapshot :=
        Files.Rendering.Build_Snapshot (Runtime.Model, Runtime.Settings);
      Layout      : constant Files.Rendering.Layout_Metrics :=
        Files.Rendering.Layouts.Calculate_Layout (Snapshot, Frame_W, Frame_H, Line_Height);

      --  A laid-out rectangle, or none when it is not shown or is empty.
      function Rect_Of (Shown : Boolean; X, Y, W, H : Natural) return Region_Rect is
        (if Shown and then W > 0 and then H > 0
         then (Valid => True, X => X, Y => Y, W => W, H => H)
         else (others => <>));
   begin
      if Frame_W = 0 or else Frame_H = 0 or else Layout.Width = 0 then
         return (others => <>);
      end if;

      case Scenario is
         when Scenario_Default =>
            --  The toolbar band spans the frame's width and always draws a distinct
            --  bar plus buttons/icons, so its layout rectangle must hold ink.
            if Layout.Toolbar_Height = 0 then
               return (others => <>);
            end if;
            return
              (Valid => True,
               X     => 0,
               Y     => Files.Rendering.Layouts.Toolbar_Y (Snapshot, Line_Height),
               W     => Layout.Width,
               H     => Layout.Toolbar_Height);

         when Scenario_Selection =>
            --  The selected item's cell rectangle must hold ink: its icon,
            --  label and selection fill render there.
            declare
               Items        : constant Files.Rendering.Layouts.Item_Layout_Vectors.Vector :=
                 Files.Rendering.Layouts.Calculate_Item_Layout (Snapshot, Layout, Line_Height);
               Target_Index : Natural := 0;
            begin
               for Item of Snapshot.Items loop
                  if Item.Selected then
                     Target_Index := Item.Visible_Index;
                     exit;
                  end if;
               end loop;

               if Target_Index = 0 then
                  return (others => <>);
               end if;

               for Cell of Items loop
                  if Cell.Visible_Index = Target_Index
                    and then Cell.Width > 0
                    and then Cell.Height > 0
                  then
                     return
                       (Valid => True,
                        X     => Cell.X,
                        Y     => Cell.Y,
                        W     => Cell.Width,
                        H     => Cell.Height);
                  end if;
               end loop;

               return (others => <>);
            end;

         --  Each overlay must hold ink where its layout places it: the
         --  rectangle the drawing and its clicks are laid out by.
         when Scenario_Context_Menu =>
            declare
               Menu : constant Files.Rendering.Layouts.Menus.Context_Menu_Layout :=
                 Files.Rendering.Layouts.Menus.Calculate_Context_Menu_Layout (Snapshot, Frame_W, Frame_H, Line_Height);
            begin
               return Rect_Of (Menu.Visible, Menu.X, Menu.Y, Menu.Width, Menu.Height);
            end;

         when Scenario_Sort_Menu =>
            declare
               Menu : constant Files.Rendering.Layouts.Menus.Sort_Menu_Layout :=
                 Files.Rendering.Layouts.Menus.Calculate_Sort_Menu_Layout
                   (Frame_W, Frame_H, Snapshot.Sort_Field, Line_Height);
            begin
               return Rect_Of (True, Menu.X, Menu.Y, Menu.Width, Menu.Height);
            end;

         when Scenario_Palette =>
            declare
               Palette : constant Files.Rendering.Layouts.Command_Palette_Layout :=
                 Files.Rendering.Layouts.Calculate_Command_Palette_Layout (Layout, Line_Height);
            begin
               return Rect_Of (True, Palette.X, Palette.Y, Palette.Width, Palette.Height);
            end;

         when Scenario_Root_Selector =>
            declare
               Selector : constant Files.Rendering.Layouts.Root_Selector_Layout :=
                 Files.Rendering.Layouts.Calculate_Root_Selector_Layout (Snapshot, Layout, Line_Height);
            begin
               return Rect_Of (True, Selector.X, Selector.Y, Selector.Width, Selector.Height);
            end;

         when Scenario_Quick_Look | Scenario_Quick_Look_Image =>
            declare
               Panel : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
                 Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
            (Layout, Line_Height, Whole => Snapshot.Preview_Window,
             Sound => Snapshot.Quick_Look.Sound.Shown);
            begin
               return Rect_Of (True, Panel.X, Panel.Y, Panel.Width, Panel.Height);
            end;

         when others =>
            return (others => <>);
      end case;
   end Scenario_Region;

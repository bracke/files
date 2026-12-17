with Files.Preference_Types;
separate (Files.Rendering.Build_Frame_Commands.Draw_Bottom_Bar)
   --  The view-mode switcher, a segmented control.
   procedure Draw_View_Switcher is
   begin
      --  The view-mode switcher is a segmented control over the view-mode region.
      declare
         --  Labels come from Files.Rendering.Layouts.View_Mode_Segments so the widths drawn
         --  here match the widths the click hit-test measures; the renderer only
         --  adds the per-cell tooltip and enabled state.
         View_Segments : Guikit.Segmented.Segment_Vectors.Vector := Files.Rendering.Layouts.View_Mode_Segments;
         Seg_Tips      : Guikit.Draw.Tooltip_Command_Vectors.Vector;
         Seg_Nodes     : Guikit.Draw.Accessibility_Node_Vectors.Vector;
         Active        : constant Natural := Files.Rendering.Layouts.View_Mode_Cell (Snapshot.View_Mode);
      begin
         for Mode in Files.Preference_Types.View_Mode loop
            declare
               Cell    : constant Positive := Files.Rendering.Layouts.View_Mode_Cell (Mode);
               Command : constant Files.Commands.Registered_Command_Id :=
                 Files.Rendering.Layouts.View_Mode_Commands (Mode);
               S       : Guikit.Segmented.Segment := View_Segments.Element (Cell);
            begin
               S.Tooltip := Command_Label (Command);
               S.Enabled := Snapshot.Command_Enabled (Command);
               View_Segments.Replace_Element (Cell, S);
            end;
         end loop;
         Guikit.Segmented.Build_Frame
           (Segments      => View_Segments,
            Active        => Active,
            Region_X      => Bottom.View_Mode_X,
            Region_Y      => Bottom_Y,
            Region_Width  => Bottom.View_Mode_Width,
            Region_Height => Layout.Bottom_Bar_Height,
            Clip_Width    => Width,
            Clip_Height   => Height,
            Line_Height   => Line_Height,
            Hover_X       => (if Has_Hover then Hover_X else -1),
            Hover_Y       => (if Has_Hover then Hover_Y else -1),
            --  Cells fill the full bar, but sit the labels on the shared bottom-bar
            --  text baseline instead of centring them in the taller cell.
            Label_Inset   => Bottom_Content_Y - Bottom_Y,
            --  Appended straight to the frame; the tooltips and nodes go
            --  through this frame's own builders below.
            Rectangles    => Result.Rectangles,
            Text          => Result.Text,
            Tooltips      => Seg_Tips,
            Accessibility => Seg_Nodes);
         --  Each cell's picture of its view: rows with a dot, a grid of
         --  squares, a table. One line high, centred in the cell, in the
         --  text colour (dimmed when the view cannot be chosen).
         for Mode in Files.Preference_Types.View_Mode loop
            declare
               Cell    : constant Positive := Files.Rendering.Layouts.View_Mode_Cell (Mode);
               Enabled : constant Boolean := View_Segments.Element (Cell).Enabled;
               Name    : constant String :=
                 (case Mode is
                     when Files.Preference_Types.Small_Icons => "view-small",
                     when Files.Preference_Types.Large_Icons => "view-large",
                     when Files.Preference_Types.Details     => "view-details");
               Asset   : constant Icon_Asset := Parsed_Icon_Asset (Name, Icon_Theme_Name);
               Cell_X  : Natural;
               Cell_W  : Natural;

               function Picture_Color (Role : Icon_Asset_Color_Role) return Render_Color is
                  pragma Unreferenced (Role);
               begin
                  return (if Enabled then Text_Color else Disabled_Text_Color);
               end Picture_Color;
            begin
               Guikit.Segmented.Cell_Bounds
                 (View_Segments, Bottom.View_Mode_X, Bottom.View_Mode_Width, Line_Height, Cell, Cell_X, Cell_W);
               declare
                  Size : constant Natural :=
                    Natural'Min (Natural'Min (Line_Height, Cell_W), Layout.Bottom_Bar_Height);
               begin
                  if Asset.Valid and then Size > 0 then
                     Add_Asset_Shapes
                       (Asset,
                        Cell_X + (Cell_W - Size) / 2,
                        Bottom_Y + (Layout.Bottom_Bar_Height - Size) / 2,
                        Size,
                        Precise  => True,
                        Color_Of => Picture_Color'Access);
                  end if;
               end;
            end;
         end loop;
         for C of Seg_Tips loop
            Add_Tooltip_Text (C.X, C.Y, C.Width, C.Height, C.Text);
         end loop;
         for N of Seg_Nodes loop
            Add_Accessibility_Node
              (N.Role,
               N.X,
               N.Y,
               N.Width,
               N.Height,
               N.Name,
               N.Description,
               N.Enabled,
               N.Selected,
               N.Focused);
         end loop;
      end;
   end Draw_View_Switcher;

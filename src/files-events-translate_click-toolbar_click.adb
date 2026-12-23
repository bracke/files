with Files.Rendering.Layouts;
separate (Files.Events.Translate_Click)
--  The toolbar (path, breadcrumbs, filter, scope chip) and the bottom bar.
procedure Toolbar_Click (Handled : out Boolean; Result : out Input_Action) is
   Toolbar          : constant Guikit.Layout.Toolbar_Layout :=
     Guikit.Layout.Calculate_Toolbar_Layout (Width, Line_Height);
   Toolbar_Top      : constant Natural := Files.Rendering.Layouts.Toolbar_Y (Layout);
   Toolbar_Input_Y  : constant Natural := Files.Rendering.Layouts.Toolbar_Box_Y (Toolbar_Top, Line_Height);
   Toolbar_Input_H  : constant Natural := Guikit.Layout.Toolbar_Input_Height (Line_Height);
   Scope_Chip       : constant Guikit.Layout.Scope_Chip_Region :=
     Files.Rendering.Layouts.Scope_Chip_Region (Toolbar, Toolbar_Top, Line_Height);
   Path_Star        : constant Files.Rendering.Layouts.Path_Favorite_Star_Bounds :=
     Files.Rendering.Layouts.Path_Favorite_Star_Region (Width, Toolbar_Top, Line_Height);
   Breadcrumb_Index : constant Natural :=
     Files.Rendering.Hit.Breadcrumb_At
       (Files.Rendering.Layouts.Calculate_Breadcrumb_Layout (Snapshot, Width, Line_Height), X, Y);
   Path_Text        : constant Files.Rendering.Layouts.Field_Text_Region :=
     Files.Rendering.Layouts.Path_Field_Text_Region (Toolbar, Width, Line_Height);
   Filter_Text      : constant Files.Rendering.Layouts.Field_Text_Region :=
     Files.Rendering.Layouts.Filter_Field_Text_Region (Toolbar, Line_Height);
   Command          : Files.Commands.Command_Id;
begin
   Handled := True;
   if Path_Star.Visible
     and then Files.Rendering.Hit.Contains (X, Y, Path_Star.X, Path_Star.Y, Path_Star.Width, Path_Star.Height)
   then
      --  The path-bar favorite star takes precedence over the breadcrumb and
      --  path-input hit zones it sits inside: a click here toggles the
      --  current directory's favorite rather than focusing the path field.
      Result := (Kind => Path_Favorite_Toggle_Input_Action);
      return;
   elsif Breadcrumb_Index /= 0 then
      Result := Breadcrumb_Action (Breadcrumb_Index);
      return;
   elsif Files.Rendering.Hit.Contains (X, Y, Path_Text.Field_X, Toolbar_Input_Y, Path_Text.Field_Width, Toolbar_Input_H)
   then
      Result :=
        Text_Click
          (Files.UI_Types.Focus_Path_Input,
           Cursor_At
             (Text        => Snapshot.Path_Input_Text,
              Text_X      => Path_Text.X,
              Click_X     => X,
              Text_Width  => Path_Text.Width,
              Focused     => Snapshot.Focus = Files.UI_Types.Focus_Path_Input));
      return;
   elsif Scope_Chip.Visible
     and then Files.Rendering.Hit.Contains (X, Y, Scope_Chip.X, Scope_Chip.Y, Scope_Chip.Width, Scope_Chip.Height)
   then
      --  The scope chip sits inside the filter section and takes precedence
      --  over the filter input hit zone: a click here cycles the search scope
      --  rather than focusing the filter field.
      Result := (Kind => Search_Scope_Toggle_Input_Action);
      return;
   elsif Files.Rendering.Hit.Contains
     (X, Y, Filter_Text.Field_X, Toolbar_Input_Y, Filter_Text.Field_Width, Toolbar_Input_H)
   then
      Result :=
        Text_Click
          (Files.UI_Types.Focus_Filter_Input,
           Cursor_At
             (Text        => Snapshot.Filter_Text,
              Text_X      => Filter_Text.X,
              Click_X     => X,
              Text_Width  => Filter_Text.Width,
              Focused     => Snapshot.Focus = Files.UI_Types.Focus_Filter_Input));
      return;
   end if;

   --  A press on the icon zoom slider begins its drag: the window sets the
   --  zoom where the pointer is for as long as the button is held.
   declare
      Slider : constant Files.Rendering.Layouts.Zoom_Slider_Span :=
        Files.Rendering.Layouts.Zoom_Slider_Of
          (Files.Rendering.Layouts.Calculate_Bottom_Bar_Layout (Width, Snapshot.Sort_Field, Line_Height));
   begin
      if Slider.Width > 0
        and then Y >= Files.Rendering.Layouts.Bottom_Bar_Y (Height, Line_Height)
        and then Y < Height
        and then X >= Slider.X
        and then X - Slider.X < Slider.Width
      then
         Result := (Kind => Files.Input_Actions.Zoom_Slider_Begin_Input_Action, Origin_X => X, others => <>);
         return;
      end if;
   end;

   Command := Files.Rendering.Hit.Toolbar_Command_At (X, Y, Width, Toolbar_Top, Line_Height);
   if Command = Files.Commands.No_Command then
      Command :=
        Files.Rendering.Hit.Bottom_Bar_Command_At
          (X, Y, Width, Height, Snapshot.Sort_Field,
           Files.Rendering.Layouts.Free_Space_Label_Width (Snapshot, Line_Height), Line_Height);
   end if;

   --  Shift on the toolbar's create button makes a folder, not a file.
   if Command = Files.Commands.Create_File_Command and then Modifiers (Guikit.Input.Shift_Key) then
      Command := Files.Commands.New_Folder_Command;
   end if;

   if Command /= Files.Commands.No_Command then
      Result := Command_Action (Command);
      return;
   end if;
   Handled := False;
   Result := No_Action;
end Toolbar_Click;

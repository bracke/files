separate (Files.Controller.Handle_Key)
--  The command palette on top: Enter activates the highlighted command, the
--  arrows, Home, End and the page keys move the highlight. Other keys are
--  its query field's (Editing_Key), or the shortcuts the palette allows.
procedure Palette_Key (Handled : out Boolean; Result : out Controller_Result) is
begin
   Handled := Modifiers = Guikit.Input.No_Modifiers;
   Result := Make_Result (Controller_Palette_Updated);
   if not Handled then
      return;
   end if;
   --  The keys below act on the rows, which may come before the first
   --  frame since the palette opened.
   Files.Overlays.Command_Palette.Ensure_Listed (Model);
   if Key = Guikit.Input.Key_Return then
      Result := Commit_Focused_Text (Model, Settings, Modifiers);
      return;
   end if;
   declare
      Navigation : constant Files.Input_Actions.Grid_Navigation := Files.Input_Actions.Grid_Navigation_Of (Key);
   begin
      case Navigation.Move is
         when Files.Input_Actions.Grid_Step =>
            Files.Model.Command_Palette.Move_Selection
              (Model, Files.Input_Actions.List_Step (Navigation, Rows => 0, Across => True));
         when Files.Input_Actions.Grid_First =>
            Files.Model.Command_Palette.Select_First (Model);
         when Files.Input_Actions.Grid_Last =>
            Files.Model.Command_Palette.Select_Last (Model);
         when Files.Input_Actions.Grid_Page_Up =>
            Files.Model.Command_Palette.Page (Model, Down => False);
         when Files.Input_Actions.Grid_Page_Down =>
            Files.Model.Command_Palette.Page (Model, Down => True);
         when Files.Input_Actions.No_Grid_Move =>
            Handled := False;
            Result := Make_Result (Controller_Ignored);
      end case;
   end;
end Palette_Key;

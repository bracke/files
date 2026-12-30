with Files.Model.Context_Menu;
separate (Files.Controller.Handle_Key)
--  The Menu key, or Shift+F10 where a keyboard has none, opens the
--  context menu on the current selection -- the keyboard equivalent of a
--  right-click -- so its rows are reachable and navigable without a mouse.
procedure Menu_Key (Handled : out Boolean; Result : out Controller_Result) is
begin
   Handled := True;
   if ((Key = Guikit.Input.Key_F10 and then Modifiers (Guikit.Input.Shift_Key))
       or else (Key = Guikit.Input.Key_Menu and then Modifiers = Guikit.Input.No_Modifiers))
     and then Files.Model.Focus (Model) = Files.UI_Types.Focus_None
   then
      if Files.Model.Tree_Panel.Has_Keyboard (Model)
        and then Files.Model.Tree_Panel.Highlighted_Search (Model) /= ""
      then
         Files.Model.Context_Menu.Open (Model, 0, 0, Files.UI_Types.Context_Menu_Search);
      elsif Files.Model.Selection.Selected_Count (Model) > 0 then
         Files.Model.Context_Menu.Open (Model, 0, 0, Files.UI_Types.Context_Menu_Item);
      else
         Files.Model.Context_Menu.Open (Model, 0, 0, Files.UI_Types.Context_Menu_Empty);
      end if;
      Result := Make_Result (Controller_Selection_Moved);
      return;
   end if;
   Handled := False;
   Result := Make_Result (Controller_Ignored);
end Menu_Key;

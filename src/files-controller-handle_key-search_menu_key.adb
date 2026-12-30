with Files.Model.Search_Bar;
separate (Files.Controller.Handle_Key)
--  The search bar's open menu owns the keyboard: Up and Down move its
--  highlight, Home and End jump to its first and last option, Enter and
--  Space choose the highlighted one, and every other key is consumed.
procedure Search_Menu_Key (Handled : out Boolean; Result : out Controller_Result) is
begin
   Handled := True;
   Result := Make_Result (Controller_Ignored);
   if Modifiers /= Guikit.Input.No_Modifiers then
      return;
   elsif Key in Guikit.Input.Key_Return | Guikit.Input.Key_Space then
      Result := Handle_Search_Option (Model, Settings, Files.Model.Search_Bar.Highlight (Model));
      return;
   end if;
   declare
      Old  : constant Positive := Files.Model.Search_Bar.Highlight (Model);
      Step : constant Integer :=
        Files.Input_Actions.List_Step
          (Files.Input_Actions.Grid_Navigation_Of (Key),
           Files.Search_Bar.Option_Count (Files.Model.Search_Bar.Menu_Of (Model)));
   begin
      if Step /= 0 then
         Files.Model.Search_Bar.Move_Highlight (Model, Step);
         Result := Changed_Result (Old, Files.Model.Search_Bar.Highlight (Model), Controller_Selection_Moved);
      end if;
   end;
end Search_Menu_Key;

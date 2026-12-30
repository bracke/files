with Files.Model.Search_Bar;
separate (Files.Controller.Handle_Key)
--  The search bar, when Tab gave one of its controls the keyboard: Left and
--  Right move between them, Enter, Space or Down work the one that has it.
--  Tab is the focus ring's, and other keys fall through, so the window's
--  shortcuts still work.
procedure Search_Bar_Key (Handled : out Boolean; Result : out Controller_Result) is
   use type Files.Search_Bar.Control;
   Which : constant Files.Search_Bar.Control := Files.Model.Search_Bar.Focused (Model);
begin
   Handled := False;
   Result := Make_Result (Controller_Ignored);
   if not Files.Model.Search_Bar.Has_Keyboard (Model) or else Modifiers /= Guikit.Input.No_Modifiers then
      return;
   end if;
   Handled := True;
   case Key is
      when Guikit.Input.Key_Return | Guikit.Input.Key_Space =>
         Result := Handle_Search_Control (Model, Settings, Which);
      when Guikit.Input.Key_Down =>
         if Which in Files.Search_Bar.Menu then
            Result := Handle_Search_Control (Model, Settings, Which);
         end if;
      when Guikit.Input.Key_Up =>
         null;
      when Guikit.Input.Key_Left =>
         if Which /= Files.Search_Bar.Control'First then
            Files.Model.Search_Bar.Give_Keyboard (Model, Files.Search_Bar.Control'Pred (Which));
            Result := Make_Result (Controller_Text_Updated);
         end if;
      when Guikit.Input.Key_Right =>
         if Which /= Files.Search_Bar.Control'Last then
            Files.Model.Search_Bar.Give_Keyboard (Model, Files.Search_Bar.Control'Succ (Which));
            Result := Make_Result (Controller_Text_Updated);
         end if;
      when others =>
         Handled := False;
   end case;
end Search_Bar_Key;

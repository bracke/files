with Files.Model.Printing;
with Files.Print_Types;
separate (Files.Controller.Handle_Key)
--  The print dialog on top owns the keyboard: Up and Down (Tab and
--  Shift+Tab too) go from row to row, Left and Right change the row's
--  value, Enter prints. Every other key is swallowed.
procedure Print_Dialog_Key (Handled : out Boolean; Result : out Controller_Result) is
   Shifted : constant Boolean :=
     Modifiers = Guikit.Input.Modifier_Set'[Guikit.Input.Shift_Key => True, others => False];
begin
   Handled := True;
   Result := Make_Result (Controller_Ignored);
   if Shifted and then Key = Guikit.Input.Key_Tab then
      Files.Model.Printing.Move_Row (Model, Down => False);
   elsif Modifiers /= Guikit.Input.No_Modifiers then
      return;
   else
      case Key is
         when Guikit.Input.Key_Up =>
            Files.Model.Printing.Move_Row (Model, Down => False);
         when Guikit.Input.Key_Down | Guikit.Input.Key_Tab =>
            Files.Model.Printing.Move_Row (Model, Down => True);
         when Guikit.Input.Key_Left | Guikit.Input.Key_Right =>
            Files.Model.Printing.Press
              (Model,
               Files.Print_Types.Step_Button
                 (Files.Model.Printing.Dialog (Model).Row, Forward => Key = Guikit.Input.Key_Right));
         when Guikit.Input.Key_Return =>
            Files.Model.Printing.Press (Model, Files.Print_Types.Print_Now);
         when others =>
            return;
      end case;
   end if;
   Result := Make_Result (Controller_Text_Updated);
end Print_Dialog_Key;

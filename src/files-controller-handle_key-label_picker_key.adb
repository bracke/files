with Files.UI_Types;
with Files.Model.Label_Picker;
separate (Files.Controller.Handle_Key)
--  The label picker on top owns the keyboard: the arrows move its
--  highlight, Home and End jump to its first and last swatch, Enter asks for the highlighted swatch to be applied (as a
--  click on it is, by the interaction layer, which holds the settings
--  path), and every other key is consumed so it does not leak through to
--  move the selection on the grid behind.
procedure Label_Picker_Key (Handled : out Boolean; Result : out Controller_Result) is
   Old : constant Natural := Files.Model.Label_Picker.Highlight (Model);

   --  Move the highlight by Step swatches and report whether it moved.
   function Moved (Step : Integer) return Controller_Result is
   begin
      Files.Model.Label_Picker.Move_Highlight (Model, Step);
      return Changed_Result (Old, Files.Model.Label_Picker.Highlight (Model), Controller_Selection_Moved);
   end Moved;
begin
   Handled := True;
   Result := Make_Result (Controller_Ignored);
   if Modifiers /= Guikit.Input.No_Modifiers then
      return;
   end if;
   case Key is
      when Guikit.Input.Key_Return =>
         Result :=
           (Make_Result (Controller_Activation_Requested) with delta
              Activation => Choose_Label,
              Label      => Files.Model.Label_Picker.Highlight_Color (Model));
      when others =>
         declare
            Step : constant Integer :=
              Files.Input_Actions.List_Step
                (Files.Input_Actions.Grid_Navigation_Of (Key), Files.UI_Types.Swatch_Count, Across => True);
         begin
            if Step /= 0 then
               Result := Moved (Step);
            end if;
         end;
   end case;
end Label_Picker_Key;

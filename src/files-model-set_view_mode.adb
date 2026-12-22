with Files.Preference_Types;
separate (Files.Model)
procedure Set_View_Mode
  (Model : in out Window_Model;
   Mode  : Files.Preference_Types.View_Mode)
is
   use type Files.Preference_Types.View_Mode;
begin
   Touch (Model);
   Model.View_Value := Mode;
   --  Folders open in place only in the Details list.
   if Mode /= Files.Preference_Types.Details and then not Model.Expanded.Is_Empty then
      Model.Expanded.Clear;
      Rebuild_Tree (Model);
   end if;
   Model.Main_View_Scroll := 0;
end Set_View_Mode;

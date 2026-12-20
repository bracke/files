with Files.Diffing;

separate (Files.Controller)
function Compare_Selected_Files (Model : in out Files.Model.Window_Model) return Controller_Result is
   Items : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Selected_Items (Model, Limit => 3);
begin
   if not Files.Model.Selection.Two_Files_Selected (Model) or else Natural (Items.Length) /= 2 then
      return Make_Result (Controller_Ignored, Files.Commands.Compare_Selected_Files_Command);
   end if;
   if Files.Diffing.Start_Window
        (To_String (Items.First_Element.Full_Path), To_String (Items.Last_Element.Full_Path))
   then
      Files.Model.Set_Error (Model, "");
   else
      Files.Model.Set_Error (Model, "error.diff.start");
   end if;
   return Make_Result (Controller_Command_Executed, Files.Commands.Compare_Selected_Files_Command);
end Compare_Selected_Files;

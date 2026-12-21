with Hostkit;
with Hostkit.Elevation;
with Hostkit.Fs;

separate (Files.Controller)
function Open_As_Administrator (Model : in out Files.Model.Window_Model) return Controller_Result is
   Folder    : constant String :=
     (if Files.Model.Selection.One_Folder_Selected (Model)
      then To_String (Files.Model.Selection.Selected_Item (Model).Full_Path)
      else Files.Model.Current_Path (Model));
   Arguments : Hostkit.String_Vectors.Vector;
begin
   if not Files.Model.Can_Elevate (Model) or else Folder = "" then
      return Make_Result (Controller_Ignored, Files.Commands.Open_As_Administrator_Command);
   end if;
   Arguments.Append (To_Unbounded_String (Folder));
   if Hostkit.Elevation.Launch (Hostkit.Fs.Own_Executable, Arguments) then
      Files.Model.Set_Error (Model, "");
      Files.Model.Note_Launch (Model, Folder);
   else
      Files.Model.Set_Error (Model, "error.elevate.start");
   end if;
   return Make_Result (Controller_Command_Executed, Files.Commands.Open_As_Administrator_Command);
exception
   when Failure : others =>
      Files.Diagnostics.Note (Failure, "Files.Controller.Open_As_Administrator");
      Files.Model.Set_Error (Model, "error.elevate.start");
      return Make_Result (Controller_Command_Executed, Files.Commands.Open_As_Administrator_Command);
end Open_As_Administrator;

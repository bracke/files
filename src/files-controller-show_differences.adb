with Files.Extracting.Folder_Report;

separate (Files.Controller)
function Show_Differences
  (Model : in out Files.Model.Window_Model;
   Left  : String;
   Right : String;
   Found : Files.Folder_Differences.Comparison) return Controller_Result
is
   Work : constant String := Files.Extracting.Folder_Report.Start (Left, Right, Found);
begin
   Files.Model.Quick_Look.Ask_Text_Window (Model, Work);
   Files.Model.Set_Error (Model, (if Work = "" then "error.extract_text.start" else ""));
   return Make_Result (Controller_Command_Executed, Files.Commands.Compare_Folders_Command);
end Show_Differences;

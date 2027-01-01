with Files.Extracting;

separate (Files.Controller)
function Extract_Text (Model : in out Files.Model.Window_Model) return Controller_Result is
   Items : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Selected_Items (Model);

   function Sources return Files.Extracting.Source_List is
      Result : Files.Extracting.Source_List (1 .. Natural (Items.Length));
      Last   : Natural := 0;
   begin
      for Item of Items loop
         if Item.Kind in Files.Types.File_Content_Kind | Files.Types.Symlink_Item then
            Last := Last + 1;
            Result (Last) := (Path => Item.Full_Path, Filetype => Item.Filetype);
         end if;
      end loop;
      return Result (1 .. Last);
   end Sources;

   Work : constant String :=
     (if Files.Model.Selection.Includes_File (Model) then Files.Extracting.Start (Sources) else "");
begin
   if not Files.Model.Selection.Includes_File (Model) then
      return Make_Result (Controller_Ignored, Files.Commands.Extract_Text_Command);
   end if;
   Files.Model.Quick_Look.Ask_Text_Window (Model, Work);
   Files.Model.Set_Error (Model, (if Work = "" then "error.extract_text.start" else ""));
   return Make_Result (Controller_Command_Executed, Files.Commands.Extract_Text_Command);
end Extract_Text;

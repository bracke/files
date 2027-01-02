with Files.Settings.Own_Commands;
separate (Files.Controller)
   function Change_Own_Commands
     (Id            : Files.Commands.Settings_Command_Id;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
   is
      use type Files.Model.Prompt_Kind;
      Running : constant Boolean := Id = Files.Commands.Run_Own_Command;
      Wanted  : constant Files.Model.Prompt_Kind :=
        (if Running then Files.Model.Prompt_Run_Command else Files.Model.Prompt_Forget_Command);
      Updated : Files.Settings.Settings_Model := Settings;
   begin
      if Files.Model.Command_Palette.Prompt_Of (Model) /= Wanted then
         Files.Model.Command_Palette.Open_Own_Prompt (Model, Wanted, Settings.Commands);
         Files.Model.Set_Error (Model, "");
         return Make_Result (Controller_Command_Executed, Id);
      end if;
      declare
         Known : constant Files.Settings.Own_Command_Vectors.Vector :=
           Files.Model.Command_Palette.Own_Commands (Model);
         Row   : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
         Typed : constant Files.Settings.Own_Command :=
           Files.Settings.Own_Commands.Typed (Files.Model.Command_Palette.Query (Model));
         Ran   : Files.Operation_Results.Operation_Result;
      begin
         if Row in 1 .. Known.Last_Index then
            Files.Model.Command_Palette.Close (Model);
            if Running then
               return Make_Result (Controller_Command_Executed, Id, Run_Own_Line (Model, Known (Row)));
            end if;
            Files.Settings.Own_Commands.Forget (Updated, To_String (Known (Row).Name));
            return Apply_Settings_Change (Id, Model, Settings, Updated, Settings_Path);
         elsif not Running or else not Files.Settings.Own_Commands.Is_Valid (Typed) then
            return Make_Result (Controller_Ignored);
         end if;
         Files.Model.Command_Palette.Close (Model);
         Ran := Run_Own_Line (Model, Typed);
         --  One that did not start is not kept: it was mistyped.
         if Ran.Status /= Files.Operation_Results.Operation_Action_Executed then
            return Make_Result (Controller_Command_Executed, Id, Ran);
         end if;
         Files.Settings.Own_Commands.Keep (Updated, Typed);
         return Apply_Settings_Change (Id, Model, Settings, Updated, Settings_Path);
      end;
   end Change_Own_Commands;

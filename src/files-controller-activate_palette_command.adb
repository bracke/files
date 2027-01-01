separate (Files.Controller)
   function Activate_Palette_Command
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result
   is
      Id : Natural;
   begin
      --  Enter may come before the first frame since the palette opened.
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Id := Files.Model.Command_Palette.Selected_Id (Model);
      if Files.Model.Command_Palette.Mode_Of (Model) = Files.Model.Palette_Prompt then
         return Answer_Prompt (Model, Settings);
      end if;
      if Files.Model.Command_Palette.Mode_Of (Model) = Files.Model.Palette_Open_With then
         declare
            Apps : constant Files.Desktop_Applications.Application_Vectors.Vector :=
              Files.Model.Command_Palette.Open_With_Applications (Model);
         begin
            if Id in 1 .. Natural (Apps.Length) then
               return Launch_Application_Result (Model, Apps.Element (Id));
            end if;
            return Make_Result (Controller_Ignored);
         end;
      end if;

      declare
         Command : constant Files.Commands.Command_Id := Files.Model.Command_Palette.Selected_Command (Model);
         Result  : Controller_Result;
      begin
         if Command = Files.Commands.No_Command then
            return Make_Result (Controller_Ignored);
         end if;
         Result := Execute_Non_Settings_Command (Command, Model, Settings, Modifiers);
         --  A command that asks for something does so in the palette.
         if Result.Status /= Controller_Ignored
           and then Files.Model.Command_Palette.Mode_Of (Model) not in Files.Model.Palette_Prompt
           and then Command /= Files.Commands.Open_With_Command
         then
            Files.Model.Command_Palette.Close (Model);
         end if;
         return Result;
      end;
   end Activate_Palette_Command;

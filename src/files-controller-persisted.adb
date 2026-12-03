separate (Files.Controller)
   function Persisted
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Taken_In      : Follow_Scope := Follow_All)
      return Files.Settings.Settings_Write_Result
   is
      Took_In : Boolean;
   begin
      declare
         Before : constant Files.Settings.Settings_Model := Settings;
         Saved  : constant Files.Settings.Settings_Write_Result :=
           Files.Settings.Storage.Persist (Settings_Path, Settings, Took_In);
      begin
         if Took_In then
            --  A rebind another process saved meanwhile is put in force here.
            Put_In_Force (Model, Before, Settings, Taken_In);
         end if;
         if not Saved.Success or else not Saved.Durable then
            Files.Model.Set_Error (Model, To_String (Saved.Error_Key));
         end if;
         return Saved;
      end;
   end Persisted;

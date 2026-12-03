separate (Files.Controller)
   procedure Persist_Held_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Closing       : Boolean := False)
   is
   begin
      if not Files.Model.Take_Held_Save (Model) then
         return;
      end if;
      declare
         Saved : constant Files.Settings.Settings_Write_Result := Persisted (Model, Settings, Settings_Path, Closing);
         pragma Unreferenced (Saved);
      begin
         null;
      end;
      Show_Saved_In_Pane (Model, Settings);
   end Persist_Held_Settings;

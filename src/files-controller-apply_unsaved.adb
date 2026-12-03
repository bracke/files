separate (Files.Controller)
   function Apply_Unsaved
     (Model       : in out Files.Model.Window_Model;
      Settings    : in out Files.Settings.Settings_Model;
      Updated     : Files.Settings.Settings_Model;
      Take_In_All : Boolean := False)
      return Files.Settings.Storage.Commit_Decision
   is
      Decision : constant Files.Settings.Storage.Commit_Decision :=
        Files.Settings.Storage.Decide_Commit (Settings, Updated);
   begin
      case Decision is
         when Files.Settings.Storage.Commit_Unchanged =>
            null;
         when Files.Settings.Storage.Commit_Refused =>
            Files.Model.Set_Error (Model, "error.settings.full");
         when Files.Settings.Storage.Commit_Accepted =>
            declare
               Before : constant Files.Settings.Settings_Model := Settings;
            begin
               Settings := Updated;
               Put_In_Force (Model, Before, Settings, (if Take_In_All then Follow_All else Follow_Own));
            end;
      end case;
      return Decision;
   end Apply_Unsaved;

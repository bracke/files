separate (Files.Controller)
   function Commit
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Updated       : Files.Settings.Settings_Model;
      Settings_Path : String;
      Own           : Follow_Scope := Follow_Own;
      Taken_In      : Follow_Scope := Follow_All)
      return Commit_Outcome is
   begin
      case Apply_Unsaved (Model, Settings, Updated, Own) is
         when Files.Settings.Storage.Commit_Unchanged =>
            return (Saved => Files.Settings.Storage.Unchanged_Result (Settings_Path), Accepted => False);
         when Files.Settings.Storage.Commit_Refused =>
            return (Saved => Files.Settings.Storage.Full_Result (Settings_Path), Accepted => False);
         when Files.Settings.Storage.Commit_Accepted =>
            return (Saved => Persisted (Model, Settings, Settings_Path, Taken_In), Accepted => True);
      end case;
   end Commit;

with Files.Model.Jobs;
with Files.Operations.Editing;
with Files.Operations.History;
with Files.Operations.Navigation;
with Files.Operations.Trash;
with Files.Undo.Journal;
with Files.Model.History;
with Files.Job_Drivers.Operation;
with Files.Undo.History;

package body Files.Controller.Operation_Commands is
   use type Files.Operation_Results.Operation_Status;
   use type Files.UI_Types.Search_Scope;

   subtype Operation_Result is Files.Operation_Results.Operation_Result;

   --  Start Kind in a helper job unless Refusal refused it.
   function Start_Unless_Refused
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Kind     : Files.Job_Drivers.Operation.Operation_Kind;
      Refusal  : Operation_Result)
      return Operation_Result is
     (if Refusal.Status /= Files.Operation_Results.Operation_Success
      then Refusal
      else Files.Job_Drivers.Operation.Start (Model, Settings, Kind));

   --  What a command without refusal checks starts from.
   No_Refusal : constant Operation_Result := (Status => Files.Operation_Results.Operation_Success, others => <>);

   function Delete_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         declare
            Refusal : constant Operation_Result := Files.Operations.Trash_Refusal (Model);
         begin
            return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Trash, Refusal);
         end;
      end if;
      return Files.Operations.Trash.Delete_Selected (Model, Settings);
   end Delete_Selected;

   function Delete_Selected_Permanently
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         return Start_Unless_Refused
           (Model, Settings, Files.Job_Drivers.Operation.Delete_Permanently,
            Files.Operations.Selection_Refusal (Model));
      end if;
      return Files.Operations.Trash.Delete_Selected_Permanently (Model, Settings);
   end Delete_Selected_Permanently;

   function Restore_Selected_From_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         return Start_Unless_Refused
           (Model, Settings, Files.Job_Drivers.Operation.Restore, Files.Operations.Selection_Refusal (Model));
      end if;
      return Files.Operations.Trash.Restore_Selected_From_Trash (Model, Settings);
   end Restore_Selected_From_Trash;

   function Empty_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Empty_Trash, No_Refusal);
      end if;
      return Files.Operations.Trash.Empty_Trash (Model, Settings);
   end Empty_Trash;

   function Duplicate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         declare
            Refusal : constant Operation_Result :=
              Files.Operations.Creation_Refusal (Model, "error.duplicate.failed");
         begin
            return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Duplicate, Refusal);
         end;
      end if;
      return Files.Operations.Editing.Duplicate_Selected (Model, Settings);
   end Duplicate_Selected;

   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Files.Operations.Archives.Archive_Format)
      return Operation_Result
   is
      use type Files.Operations.Archives.Archive_Format;
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         declare
            Refusal : constant Operation_Result :=
              Files.Operations.Creation_Refusal (Model, "error.compress.failed");
         begin
            return Start_Unless_Refused
              (Model, Settings,
               (if Format = Files.Operations.Archives.Zip_Archive then Files.Job_Drivers.Operation.Compress_Zip
                else Files.Job_Drivers.Operation.Compress_Seven_Zip),
               Refusal);
         end;
      end if;
      return Files.Operations.Archives.Compress_Selected (Model, Settings, Format);
   end Compress_Selected;

   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         declare
            Refusal : constant Operation_Result :=
              Files.Operations.Creation_Refusal (Model, "error.extract.failed");
         begin
            return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Extract, Refusal);
         end;
      end if;
      return Files.Operations.Archives.Extract_Selected (Model, Settings);
   end Extract_Selected;

   function Generate_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         return Start_Unless_Refused
           (Model, Settings, Files.Job_Drivers.Operation.Generate_Thumbnails,
            Files.Operations.Selection_Refusal (Model));
      end if;
      return Files.Operations.Editing.Generate_Selected_Thumbnails (Model, Settings);
   end Generate_Thumbnails;

   function Run_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model) then
         declare
            Refusal : constant Operation_Result := Files.Operations.Search_Refusal (Model);
         begin
            return Start_Unless_Refused
              (Model, Settings,
               (if Scope = Files.UI_Types.Search_Contents then Files.Job_Drivers.Operation.Search_Contents
                else Files.Job_Drivers.Operation.Search_Names),
               Refusal);
         end;
      end if;
      return Files.Operations.Navigation.Run_Search (Model, Settings, Scope);
   end Run_Search;

   function Undo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model)
        and then Files.Undo.Journal.Journals_Newest (Files.Model.History.State (Model), Files.Undo.History.Undo_Side)
      then
         return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Undo, No_Refusal);
      end if;
      return Files.Operations.History.Undo_Last (Model, Settings);
   end Undo_Last;

   function Redo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Model.Jobs.Background_Transfers (Model)
        and then Files.Undo.Journal.Journals_Newest (Files.Model.History.State (Model), Files.Undo.History.Redo_Side)
      then
         return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Redo, No_Refusal);
      end if;
      return Files.Operations.History.Redo_Last (Model, Settings);
   end Redo_Last;

end Files.Controller.Operation_Commands;

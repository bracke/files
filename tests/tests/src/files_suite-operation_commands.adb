with Files.Controller.Operation_Commands;
with Files.Model.Jobs;
with Files.Operations.Editing;
with Files.Operations.History;
with Files.Operations.Navigation;
with Files.Operations.Trash;

package body Files_Suite.Operation_Commands is

   package Window renames Files.Controller.Operation_Commands;

   function Background (Model : Files.Model.Window_Model) return Boolean is
     (Files.Model.Jobs.Background_Transfers (Model));

   function Delete_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Delete_Selected (Model, Settings)
      else Files.Operations.Trash.Delete_Selected (Model, Settings));

   function Delete_Selected_Permanently
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Delete_Selected_Permanently (Model, Settings)
      else Files.Operations.Trash.Delete_Selected_Permanently (Model, Settings));

   function Restore_Selected_From_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Restore_Selected_From_Trash (Model, Settings)
      else Files.Operations.Trash.Restore_Selected_From_Trash (Model, Settings));

   function Empty_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Empty_Trash (Model, Settings)
      else Files.Operations.Trash.Empty_Trash (Model, Settings));

   function Duplicate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Duplicate_Selected (Model, Settings)
      else Files.Operations.Editing.Duplicate_Selected (Model, Settings));

   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Files.Operations.Archives.Archive_Format)
      return Operation_Result is
     (if Background (Model) then Window.Compress_Selected (Model, Settings, Format)
      else Files.Operations.Archives.Compress_Selected (Model, Settings, Format));

   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Extract_Selected (Model, Settings)
      else Files.Operations.Archives.Extract_Selected (Model, Settings));

   function Generate_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Generate_Thumbnails (Model, Settings)
      else Files.Operations.Editing.Generate_Selected_Thumbnails (Model, Settings));

   function Run_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope)
      return Operation_Result is
     (if Background (Model) then Window.Run_Search (Model, Settings, Scope)
      else Files.Operations.Navigation.Run_Search (Model, Settings, Scope));

   function Undo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Undo_Last (Model, Settings)
      else Files.Operations.History.Undo_Last (Model, Settings));

   function Redo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Redo_Last (Model, Settings)
      else Files.Operations.History.Redo_Last (Model, Settings));

end Files_Suite.Operation_Commands;

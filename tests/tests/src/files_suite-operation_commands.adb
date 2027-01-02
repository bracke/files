with Ada.Strings.Unbounded;
with Files.Controller.Operation_Commands;
with Files.File_System.Search;
with Files.Model.Filtering;
with Files.Model.Jobs;
with Files.Operations.Editing;
with Files.Operations.History;
with Files.Operations.Trash;
with Files.Refresh.Testing;

package body Files_Suite.Operation_Commands is

   use Ada.Strings.Unbounded;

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
      Format   : Files.Operations.Archives.New_Archive_Format)
      return Operation_Result is
     (if Background (Model) then Window.Compress_Selected (Model, Settings, Format)
      else Files.Operations.Archives.Compress_Selected (Model, Settings, Format));

   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Extract_Selected (Model, Settings)
      else Files.Operations.Archives.Extract_Selected (Model, Settings));

   function Rotate_Selected
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Clockwise : Boolean)
      return Operation_Result is
     (if Background (Model) then Window.Rotate_Selected (Model, Settings, Clockwise)
      else Files.Operations.Editing.Rotate_Selected (Model, Settings, (if Clockwise then 1 else 3)));

   function Generate_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (if Background (Model) then Window.Generate_Thumbnails (Model, Settings)
      else Files.Operations.Editing.Generate_Selected_Thumbnails (Model, Settings));

   --  A search made at once, as its helper makes it, its results shown.
   function Search_Here
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope)
      return Operation_Result
   is
      use type Files.Operation_Results.Operation_Status;
      Refusal : constant Operation_Result := Files.Operations.Search_Refusal (Model);
      Root    : constant String := Files.Model.Current_Path (Model);
      Query   : constant String := Files.Model.Filtering.Query (Model);
   begin
      if Refusal.Status /= Files.Operation_Results.Operation_Success then
         return Refusal;
      end if;
      declare
         Found : constant Files.File_System.Search.Folder_Search_Result :=
           Files.Refresh.Testing.Search_View (Root, Query, Scope, Settings);
      begin
         if not Found.Success then
            Files.Model.Set_Error (Model, To_String (Found.Error_Key), Root);
            return (Status => Files.Operation_Results.Operation_Failed, Error_Key => Found.Error_Key, others => <>);
         end if;
         Files.Refresh.Reinstall_Listing
           (Model, Found.Items, Found.Signature,
            Searched    => Scope,
            Query       => Query,
            New_Results => True,
            Show_Hidden => Settings.Show_Hidden_Files,
            Error_Line  => To_String (Found.Notice));
         return (Status => Files.Operation_Results.Operation_Success,
                 Path   => To_Unbounded_String (Root), others => <>);
      end;
   end Search_Here;

   function Run_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope)
      return Operation_Result is
     (if Background (Model) then Window.Run_Search (Model, Settings, Scope)
      else Search_Here (Model, Settings, Scope));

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

with Files.Model;
with Files.Operation_Results;
with Files.Operations.Archives;
with Files.Settings;
with Files.UI_Types;

--  Files.Controller.Operation_Commands as the suite runs it. A window
--  always runs these commands in a helper job, so the controller's commands
--  always start one; a model the suite leaves with background transfers off
--  (Files.Model.Jobs.Background_Transfers) runs them in place instead, as a
--  helper runs them in its own process (Files.Operations), so a test can
--  check what the work does without a helper between. The suites rename
--  this package as Operation_Commands.
package Files_Suite.Operation_Commands is

   subtype Operation_Result is Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Delete_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Delete_Selected_Permanently
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Restore_Selected_From_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Empty_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Duplicate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @param Format Archive container format to produce.
   --  @return Structured operation result.
   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Files.Operations.Archives.New_Archive_Format)
      return Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model with the selection.
   --  @param Settings Settings the operation runs with.
   --  @param Clockwise To the right, else to the left.
   --  @return Structured operation result.
   function Rotate_Selected
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Clockwise : Boolean)
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Generate_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model holding the query and current folder.
   --  @param Settings Settings model used for directory classification.
   --  @param Scope Search by name or by content.
   --  @return Structured operation result.
   function Run_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope)
      return Operation_Result;

   --  @param Model Window model carrying the undo history.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Undo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  @param Model Window model carrying the redo history.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Redo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

end Files_Suite.Operation_Commands;

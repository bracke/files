with Files.Operations.Archives;
with Files.Operations.Editing;
with Files.UI_Types;
with Files.Items;
with Files.Media_Facts;
with Files.Model;
with Files.Operation_Results;
with Files.Operations;
with Files.Settings;

--  The selection, trash, search, thumbnail and history commands a window
--  runs in a helper job, as every window does (Controller.Open_Window). The
--  one unit that sees both sides: Files.Operations never starts a job, and a
--  helper job (Files.Job_Drivers.Operation.Helper) runs the in-process work.
--  Each asks the command's refusal checks before it starts a job, as the
--  in-process command does before it runs; only an Undo or Redo whose entry
--  its journal could not hold runs in the window.
package Files.Controller.Operation_Commands is

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Delete_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Delete_Selected_Permanently
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Restore_Selected_From_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Empty_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Duplicate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @param Format Archive container format to produce.
   --  @param Password What a ZIP's files, or a 7z archive with its names, are encrypted with; "" for none.
   --  @return Structured operation result.
   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Files.Operations.Archives.New_Archive_Format;
      Password : String := "")
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  Extract archives the user was asked about: for their password, or for
   --  which file or folder in one.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @param Archives The archives, whatever is selected now.
   --  @param Password Their password, "" for none given.
   --  @param Entry_Name The one file or folder to extract (Files.Operations.Archives.Extract_Selected).
   --  @return Structured operation result.
   function Extract_Archives
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Archives : Files.Items.Item_Vectors.Vector;
      Password : String := "";
      Entry_Name : String := "")
      return Files.Operation_Results.Operation_Result
     with Pre => not Archives.Is_Empty and then (Password /= "" or else Entry_Name /= "");

   --  Turn the selected pictures a quarter, in a helper job.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reloads.
   --  @param Clockwise To the right, else to the left.
   --  @return Structured operation result.
   function Rotate_Selected
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Clockwise : Boolean)
      return Files.Operation_Results.Operation_Result;

   --  Copy the selected pictures at another size or in another format, in a
   --  helper job.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reloads.
   --  @param Target The copies' format.
   --  @param Size Their size as typed (Files.Prompts.Typed_Picture_Size); only
   --    with Same_Format.
   --  @param Crop The part of each that is copied, as typed (Files.Prompts.Typed_Crop),
   --    in place of Size; "" for all of it.
   --  @return Structured operation result.
   function Copy_Pictures
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Target   : Files.Operations.Editing.Picture_Target;
      Size     : String := "";
      Crop     : String := "")
      return Files.Operation_Results.Operation_Result;

   --  Change one thing a music file says of itself, in a helper job.
   --
   --  @param Model Window model that shows it.
   --  @param Settings Settings model used for directory reloads.
   --  @param Song The music file, alone.
   --  @param Field What to change.
   --  @param Value What it is to say; "" takes it out.
   --  @return Structured operation result.
   function Set_Sound_Detail
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Song     : Files.Items.Item_Vectors.Vector;
      Field    : Files.Media_Facts.Sound_Field;
      Value    : String)
      return Files.Operation_Results.Operation_Result;

   --  Make one document of the selected PDFs, in a helper job.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Join_PDFs
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  Make PDFs of pages of the selected one, in a helper.
   --
   --  @param Model Window model with the PDF selected.
   --  @param Settings Settings model.
   --  @param Pages The pages as typed (Files.Prompts.Typed_Pages).
   --  @return The start of it, or why there is none.
   function Take_Pages
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Pages    : String)
      return Files.Operation_Results.Operation_Result;

   --  Change the permissions of the selected items and of everything in the
   --  selected folders, in a helper job.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reloads.
   --  @param Mode The permissions as typed (Files.Prompts.Typed_Mode).
   --  @return Structured operation result.
   function Set_Tree_Permissions
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Mode     : String)
      return Files.Operation_Results.Operation_Result;

   --  Change when the selected items were last changed, in a helper job.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reloads.
   --  @param Modified The time as typed (Files.Prompts.Typed_Time).
   --  @return Structured operation result.
   function Set_Modified_Time
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Modified : String)
      return Files.Operation_Results.Operation_Result;

   --  Write over the selected items and delete them for good, in a helper
   --  job.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Erase_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  Add the selection to an archive that is there, in a helper job.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @param Archive The archive's full path.
   --  @return Structured operation result.
   function Add_To_Archive
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Archive  : String)
      return Files.Operation_Results.Operation_Result;

   --  Make a new file (or folder) in the current folder from a template, in a
   --  helper job.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @param Template The template, alone.
   --  @return Structured operation result.
   function New_From_Template
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Template : Files.Items.Item_Vectors.Vector)
      return Files.Operation_Results.Operation_Result
     with Pre => not Template.Is_Empty;

   --  Generate cached thumbnails for the selected items, in a helper job, so
   --  decoding a large selection never holds up the window.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Generate_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  @param Model Window model holding the query and current folder.
   --  @param Settings Settings model used for directory classification.
   --  @param Scope Search by name or by content.
   --  @return Structured operation result.
   function Run_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope)
      return Files.Operation_Results.Operation_Result;

   --  Undo the newest action. A helper replays only what its journal hands
   --  it, so an entry too large for the journal is undone in process.
   --
   --  @param Model Window model carrying the undo history.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Undo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

   --  Redo the newest undone action, like Undo_Last.
   --
   --  @param Model Window model carrying the redo history.
   --  @param Settings Settings model used for directory reloads.
   --  @return Structured operation result.
   function Redo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result;

end Files.Controller.Operation_Commands;

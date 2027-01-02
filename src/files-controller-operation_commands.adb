with Files.Refresh;
with Files.Operations.History;
with Files.Undo.Journal;
with Files.Model.History;
with Files.Job_Drivers.Operation;
with Files.Undo.History;

package body Files.Controller.Operation_Commands is
   use type Files.Operation_Results.Operation_Status;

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
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Trash, Files.Operations.Trash_Refusal (Model)));

   function Delete_Selected_Permanently
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Delete_Permanently,
         Files.Operations.Selection_Refusal (Model)));

   function Restore_Selected_From_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Restore, Files.Operations.Selection_Refusal (Model)));

   function Empty_Trash
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Empty_Trash, No_Refusal));

   function Duplicate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Duplicate,
         Files.Operations.Creation_Refusal (Model, "error.duplicate.failed")));

   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Files.Operations.Archives.New_Archive_Format;
      Password : String := "")
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.compress.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         elsif Password /= "" then
           Files.Job_Drivers.Operation.Start
             (Model, Settings,
              (if Format in Files.Operations.Archives.Seven_Zip_Archive
               then Files.Job_Drivers.Operation.Compress_Encrypted
               else Files.Job_Drivers.Operation.Compress_Protected),
              Password => Password)
         else
           Files.Job_Drivers.Operation.Start
             (Model, Settings,
              (case Format is
                  when Files.Operations.Archives.Zip_Archive => Files.Job_Drivers.Operation.Compress_Zip,
                  when Files.Operations.Archives.Seven_Zip_Archive => Files.Job_Drivers.Operation.Compress_Seven_Zip,
                  when Files.Operations.Archives.Tar_Zstandard_Archive =>
                    Files.Job_Drivers.Operation.Compress_Zstandard,
                  when Files.Operations.Archives.Tar_Gzip_Archive => Files.Job_Drivers.Operation.Compress_Gzip,
                  when Files.Operations.Archives.Tar_Xz_Archive => Files.Job_Drivers.Operation.Compress_Xz)));
   end Compress_Selected;

   function Copy_Pictures
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Target   : Files.Operations.Editing.Picture_Target;
      Size     : String := "";
      Crop     : String := "")
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.picture.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings,
                 (case Target is
                     when Files.Operations.Editing.Same_Format =>
                       (if Crop = "" then Files.Job_Drivers.Operation.Resize_Pictures
                        else Files.Job_Drivers.Operation.Crop_Pictures),
                     when Files.Operations.Editing.No_Details  => Files.Job_Drivers.Operation.Remove_Picture_Details,
                     when Files.Operations.Editing.To_PNG      => Files.Job_Drivers.Operation.Convert_To_PNG,
                     when Files.Operations.Editing.To_JPEG     => Files.Job_Drivers.Operation.Convert_To_JPEG),
                 Entry_Name => (if Crop = "" then Size else Crop)));
   end Copy_Pictures;

   function Set_Sound_Detail
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Song     : Files.Items.Item_Vectors.Vector;
      Field    : Files.Media_Facts.Sound_Field;
      Value    : String)
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.tags.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings, Files.Job_Drivers.Operation.Set_Sound_Detail, Archives => Song,
                 Entry_Name => Files.Media_Facts.Detail_Text (Field, Value)));
   end Set_Sound_Detail;

   function Join_PDFs
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Join_PDFs,
         Files.Operations.Creation_Refusal (Model, "error.join.failed")));

   function Take_Pages
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Pages    : String)
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.pages.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings, Files.Job_Drivers.Operation.Take_Pages, Entry_Name => Pages));
   end Take_Pages;

   function Set_Tree_Permissions
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Mode     : String)
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.permissions.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings, Files.Job_Drivers.Operation.Set_Tree_Permissions, Entry_Name => Mode));
   end Set_Tree_Permissions;

   function Set_Modified_Time
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Modified : String)
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.date.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings, Files.Job_Drivers.Operation.Change_Date, Entry_Name => Modified));
   end Set_Modified_Time;

   function Erase_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Erase, Files.Operations.Selection_Refusal (Model)));

   function Add_To_Archive
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Archive  : String)
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Selection_Refusal (Model);
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings, Files.Job_Drivers.Operation.Add_To_Archive, Entry_Name => Archive));
   end Add_To_Archive;

   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Extract,
         Files.Operations.Creation_Refusal (Model, "error.extract.failed")));

   function Extract_Archives
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Archives : Files.Items.Item_Vectors.Vector;
      Password : String := "";
      Entry_Name : String := "")
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.extract.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings, Files.Job_Drivers.Operation.Extract, Archives, Password, Entry_Name));
   end Extract_Archives;

   function New_From_Template
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Template : Files.Items.Item_Vectors.Vector)
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Creation_Refusal (Model, "error.template.failed");
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Job_Drivers.Operation.Start
                (Model, Settings, Files.Job_Drivers.Operation.New_From_Template, Template));
   end New_From_Template;

   function Rotate_Selected
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Clockwise : Boolean)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings,
         (if Clockwise then Files.Job_Drivers.Operation.Rotate_Right else Files.Job_Drivers.Operation.Rotate_Left),
         Files.Operations.Selection_Refusal (Model)));

   function Generate_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Start_Unless_Refused
        (Model, Settings, Files.Job_Drivers.Operation.Generate_Thumbnails,
         Files.Operations.Selection_Refusal (Model)));

   function Run_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope)
      return Operation_Result
   is
      Refusal : constant Operation_Result := Files.Operations.Search_Refusal (Model);
   begin
      return
        (if Refusal.Status /= Files.Operation_Results.Operation_Success then Refusal
         else Files.Refresh.Start_Search (Model, Settings, Scope));
   end Run_Search;

   function Undo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Undo.Journal.Journals_Newest (Files.Model.History.State (Model), Files.Undo.History.Undo_Side) then
         return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Undo, No_Refusal);
      end if;
      return Files.Operations.History.Undo_Last (Model, Settings);
   end Undo_Last;

   function Redo_Last
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
   begin
      if Files.Undo.Journal.Journals_Newest (Files.Model.History.State (Model), Files.Undo.History.Redo_Side) then
         return Start_Unless_Refused (Model, Settings, Files.Job_Drivers.Operation.Redo, No_Refusal);
      end if;
      return Files.Operations.History.Redo_Last (Model, Settings);
   end Redo_Last;

end Files.Controller.Operation_Commands;

with Files.Media_Facts;
with Ada.Calendar;
with Files.Operations.Metadata;
with Files.Prompts;
with Files.Operations.History;
with Files.Operations.Archives;
with Files.Operations.Editing;
with Files.Operations.Trash;
with Files.Model.Recent;
with Files.Model.Filtering;
with Files.UI_Types;
with Ada.IO_Exceptions;
with Ada.Streams;
with Ada.Strings.Unbounded;
with Files.Undo.Journal;
with Files.Jobs.Records;
with Files.Model.History;
with Files.Model.Selection;
with Files.Operations;
with Files.Jobs.Helper_Modes;
with Files.Jobs.Process;
with Hostkit.Fs;

package body Files.Job_Drivers.Operation.Helper is
   use Ada.Strings.Unbounded;

   procedure Run_Helper (Directory : String) is
      use type Files.UI_Types.Search_Scope;
      Work  : Request;
      Done  : Outcome;
      Model : Files.Model.Window_Model;

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         Write_Outcome (Stream, Done);
      end Write;

      function Change_Date return Files.Operation_Results.Operation_Result is
         Modified : Ada.Calendar.Time;
      begin
         if not Files.Prompts.Typed_Time (To_String (Work.Entry_Name), Modified) then
            raise Ada.IO_Exceptions.Data_Error;
         end if;
         return Files.Operations.Metadata.Set_Modified_Time (Model, Modified, Work.Settings);
      end Change_Date;

      function Change_Permissions return Files.Operation_Results.Operation_Result is
         Mode : Natural;
      begin
         if not Files.Prompts.Typed_Mode (To_String (Work.Entry_Name), Mode) then
            raise Ada.IO_Exceptions.Data_Error;
         end if;
         return Files.Operations.Metadata.Set_Tree_Permissions (Model, Mode, Work.Settings);
      end Change_Permissions;
   begin
      Work := Read_Request (Hostkit.Fs.Join (Directory, Files.Jobs.Process.Request_File));
      Done.Kind := Work.Kind;
      Files.Model.Initialize (Model, To_String (Work.Root), Work.Selected, To_String (Work.Home));
      if Work.Recent then
         Files.Model.Navigate_Recent (Model, Work.Selected);
      end if;
      declare
         use type Files.Undo.Journal.Read_Outcome;
         Journal : Files.Undo.Journal.Journal_Contents;
      begin
         if Files.Undo.Journal.Read (Directory, Journal) /= Files.Undo.Journal.Read_Whole then
            raise Ada.IO_Exceptions.Data_Error;
         end if;
         Files.Model.History.Restore (Model, Journal.Undo, Journal.Redo, Journal.State);
      end;
      Files.Undo.Journal.Save
        (Files.Model.History.State (Model),
         Mode =>
           (if Work.Kind in Trash | Undo | Redo then Files.Undo.Journal.Must_Commit
            else Files.Undo.Journal.Best_Effort));
      --  The window shows search results: so does this model, which
      --  shows every one it holds whatever the query, and its reload
      --  searches again rather than list the folder in their place.
      if Work.Searched /= Files.UI_Types.Filter_Here then
         Files.Model.Filtering.Note_Search_Results (Model, Work.Searched, To_String (Work.Query));
         Files.Model.Filtering.Set_Filter (Model, To_String (Work.Query));
         if Work.Leave_Results then
            Files.Model.Filtering.Note_Search_Stopped (Model);
         end if;
      end if;
      Files.Model.Selection.Select_All_Visible (Model);
      Done.Result :=
        (case Work.Kind is
            when Duplicate => Files.Operations.Editing.Duplicate_Selected (Model, Work.Settings),
            when Compress_Zip =>
              Files.Operations.Archives.Compress_Selected (Model, Work.Settings, Files.Operations.Archives.Zip_Archive),
            when Compress_Seven_Zip =>
              Files.Operations.Archives.Compress_Selected (Model, Work.Settings,
                                                           Files.Operations.Archives.Seven_Zip_Archive),
            when Compress_Zstandard =>
              Files.Operations.Archives.Compress_Selected (Model, Work.Settings,
                                                           Files.Operations.Archives.Tar_Zstandard_Archive),
            when Compress_Gzip =>
              Files.Operations.Archives.Compress_Selected (Model, Work.Settings,
                                                           Files.Operations.Archives.Tar_Gzip_Archive),
            when Compress_Xz =>
              Files.Operations.Archives.Compress_Selected (Model, Work.Settings,
                                                           Files.Operations.Archives.Tar_Xz_Archive),
            when Compress_Protected =>
              Files.Operations.Archives.Compress_Selected
                (Model, Work.Settings, Files.Operations.Archives.Zip_Archive,
                 Password => Files.Jobs.Helper_Modes.Given_Secret),
            when Compress_Encrypted =>
              Files.Operations.Archives.Compress_Selected
                (Model, Work.Settings, Files.Operations.Archives.Seven_Zip_Archive,
                 Password => Files.Jobs.Helper_Modes.Given_Secret),
            when Add_To_Archive =>
              Files.Operations.Archives.Add_Selected (Model, Work.Settings, Archive => To_String (Work.Entry_Name)),
            when Extract =>
              Files.Operations.Archives.Extract_Selected
                (Model, Work.Settings,
                 Password   => (if Work.Has_Password then Files.Jobs.Helper_Modes.Given_Secret else ""),
                 Entry_Name => To_String (Work.Entry_Name)),
            when Trash => Files.Operations.Trash.Delete_Selected (Model, Work.Settings),
            when Delete_Permanently => Files.Operations.Trash.Delete_Selected_Permanently (Model, Work.Settings),
            when Restore => Files.Operations.Trash.Restore_Selected_From_Trash (Model, Work.Settings),
            when Empty_Trash => Files.Operations.Trash.Empty_Trash (Model, Work.Settings),
            when Undo => Files.Operations.History.Undo_Last (Model, Work.Settings),
            when Redo => Files.Operations.History.Redo_Last (Model, Work.Settings),
            when Generate_Thumbnails => Files.Operations.Editing.Generate_Selected_Thumbnails (Model, Work.Settings),
            when New_From_Template => Files.Operations.Editing.Create_From_Template (Model, Work.Settings),
            when Rotate_Left       => Files.Operations.Editing.Rotate_Selected (Model, Work.Settings, 3),
            when Rotate_Right      => Files.Operations.Editing.Rotate_Selected (Model, Work.Settings, 1),
            when Change_Date       => Change_Date,
            when Resize_Pictures   =>
              Files.Operations.Editing.Copy_Pictures
                (Model, Work.Settings, Files.Prompts.Typed_Picture_Size (To_String (Work.Entry_Name)),
                 Files.Operations.Editing.Same_Format),
            when Convert_To_PNG    =>
              Files.Operations.Editing.Copy_Pictures
                (Model, Work.Settings, (others => <>), Files.Operations.Editing.To_PNG),
            when Convert_To_JPEG   =>
              Files.Operations.Editing.Copy_Pictures
                (Model, Work.Settings, (others => <>), Files.Operations.Editing.To_JPEG),
            when Crop_Pictures     =>
              Files.Operations.Editing.Copy_Pictures
                (Model, Work.Settings, (others => <>), Files.Operations.Editing.Same_Format,
                 Crop => Files.Prompts.Typed_Crop (To_String (Work.Entry_Name))),
            when Remove_Picture_Details =>
              Files.Operations.Editing.Copy_Pictures
                (Model, Work.Settings, (others => <>), Files.Operations.Editing.No_Details),
            when Join_PDFs         => Files.Operations.Editing.Join_PDFs (Model, Work.Settings),
            when Take_Pages        =>
              Files.Operations.Editing.Take_Pages
                (Model, Work.Settings, Files.Prompts.Typed_Pages (To_String (Work.Entry_Name))),
            when Set_Tree_Permissions => Change_Permissions,
            when Erase             =>
              Files.Operations.Trash.Delete_Selected_Permanently (Model, Work.Settings, Erase => True),
            when Set_Sound_Detail  =>
              Files.Operations.Editing.Set_Sound_Detail
                (Model, Work.Settings, Files.Media_Facts.Detail_Field (To_String (Work.Entry_Name)),
                 Files.Media_Facts.Detail_Value (To_String (Work.Entry_Name))));
      Files.Undo.Journal.Save (Files.Model.History.State (Model));
      Done.Visible_Error := To_Unbounded_String
        (if Files.Model.Last_Error_Key (Model) = "" then To_String (Done.Result.Error_Key)
         else Files.Model.Last_Error_Key (Model));
      --  The message's {path} and the notice beside it travel with the key.
      if Files.Model.Last_Error_Key (Model) /= "" then
         Done.Visible_Error_Path := To_Unbounded_String (Files.Model.Last_Error_Path (Model));
         Done.Visible_Notice := To_Unbounded_String (Files.Model.Last_Error_Notice (Model));
      end if;
      Done.Recent := Files.Model.Recent.In_Recent_View (Model);
      if Work.Kind not in Changes_In_Place then
         --  What the operation made or acted on is selected; where items
         --  were only changed, the window's own selection stays.
         Done.Selection := To_Unbounded_String (Files.Model.Selection.Selected_Name (Model));
         Done.Selection_Path :=
           (if Files.Model.Selection.Selected_Count (Model) > 0
            then Files.Model.Selection.Selected_Item (Model).Full_Path
            else Null_Unbounded_String);
      end if;
      Done.Searched :=
        (if Files.Model.Filtering.Search_Results_Are_Active (Model)
         then Files.Model.Filtering.Search_Scope_Of (Model)
         else Files.UI_Types.Filter_Here);
      for Row of Files.Model.Visible_Rows (Model) loop
         Done.Items.Append (Row.Item);
      end loop;
      Done.Signature := Files.Model.Directory_Signature_Of (Model);
      Done.Moves := Files.Model.Recent.Take_Path_Moves (Model);
      Files.Jobs.Records.Publish_Result (Directory, Write'Access);
   end Run_Helper;

end Files.Job_Drivers.Operation.Helper;

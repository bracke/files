with Files.File_System_Types;
with Files.Model;
with Files.Operation_Results;
with Files.Settings;
with Files.Items;
private with Files.Types;
private with Files.UI_Types;
private with Ada.Streams;

--  Long operations execute in a helper using an isolated model.
package Files.Job_Drivers.Operation is
   type Operation_Kind is
     (Duplicate, Compress_Zip, Compress_Seven_Zip, Compress_Zstandard, Compress_Gzip, Compress_Xz, Compress_Protected,
      Compress_Encrypted,
      Extract, Add_To_Archive,
      Trash, Delete_Permanently, Restore, Empty_Trash, Undo, Redo, Generate_Thumbnails, New_From_Template,
      Rotate_Left, Rotate_Right, Change_Date, Set_Tree_Permissions,
      Resize_Pictures, Convert_To_PNG, Convert_To_JPEG, Crop_Pictures, Remove_Picture_Details, Join_PDFs, Take_Pages,
      Erase,
      Set_Sound_Detail);

   --  The kinds that change the selected items where they are: after one the
   --  window's own selection stays.
   subtype Changes_In_Place is Operation_Kind range Rotate_Left .. Set_Tree_Permissions;

   --  The kinds that make copies of the selected pictures.
   subtype Picture_Copies is Operation_Kind range Resize_Pictures .. Remove_Picture_Details;

   --  The kinds that make a new archive of the selection.
   subtype Compressing is Operation_Kind range Compress_Zip .. Compress_Encrypted;

   --  @param Model Window to arm with a background operation and modal progress.
   --  @param Settings Immutable settings snapshot.
   --  @param Kind Operation to execute.
   --  @param Archives What an extraction that was asked about is of,
   --  whatever is selected now, or the template a new file is made from;
   --  empty for the selection.
   --  @param Password What opens them, or what a new archive is encrypted with. It is handed to the helper, not
   --  written into its request.
   --  @param Entry_Name The one file or folder of an archive to extract, as a
   --  path in it (a folder's with / at its end), "" for all it holds; the full
   --  path of the archive the selection is added to; the time
   --  (Files.Prompts.Typed_Time), the size (Typed_Picture_Size), the part (Typed_Crop), the pages
   --  (Typed_Pages) or the permissions (Typed_Mode) the selection is to have;
   --  or what the music file is to say (Files.Media_Facts.Detail_Text).
   --  @return Immediate launch result; completion is collected by Advance.
   function Start
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Kind : Operation_Kind;
      Archives : Files.Items.Item_Vectors.Vector := Files.Items.Item_Vectors.Empty_Vector;
      Password : String := "";
      Entry_Name : String := "") return Files.Operation_Results.Operation_Result
     with Pre =>
       (case Kind is
           when New_From_Template  => not Archives.Is_Empty and then Password = "" and then Entry_Name = "",
           when Extract            => Archives.Is_Empty = (Password = "" and then Entry_Name = ""),
           when Compress_Protected | Compress_Encrypted
                                      => Archives.Is_Empty and then Password /= "" and then Entry_Name = "",
           when Add_To_Archive | Change_Date | Resize_Pictures | Crop_Pictures | Take_Pages
              | Set_Tree_Permissions
                                      => Archives.Is_Empty and then Password = "" and then Entry_Name /= "",
           when Set_Sound_Detail   => not Archives.Is_Empty and then Password = "" and then Entry_Name /= "",
           when others             => Archives.Is_Empty and then Password = "" and then Entry_Name = "");

   --  @param Model Window owning a helper session.
   --  @param Settings Current settings used when refreshing after completion.
   --  @return Pending success, or the completed operation result.
   function Advance
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Files.Operation_Results.Operation_Result;

private
   --  A test seam (Files.Job_Drivers.Operation.Testing): when set, Advance calls it
   --  once the journal is merged and the undo recovered. It raises, so
   --  Advance fails as if its view work had: the failure is the test's own.
   type Merge_Hook is access procedure (Model : in out Files.Model.Window_Model);
   After_Merge : Merge_Hook := null;

   --  Normal operations run against an absolute directory. The Recent view is
   --  synthetic and is represented by an empty root.
   function Request_Path_Is_Consistent
     (Root   : String;
      Recent : Boolean) return Boolean;

   --  The wire records a job and its helper (Files.Job_Drivers.Operation.Helper)
   --  exchange: the window's request, and what the helper did.
   type Request is record
      Kind     : Operation_Kind;
      Root     : Files.Types.UString;
      Recent   : Boolean;
      --  The window's home (Files.Model.Home_Path), so the helper's model
      --  has the home the window has, not one found again by other rules.
      Home     : Files.Types.UString;
      Query    : Files.Types.UString;
      --  The scope whose results the window shows (Query found them), or
      --  Filter_Here when it shows a folder's listing: the helper's model
      --  shows them too, so its reload searches again as the window's own
      --  would (Operations' Reload_Current_Directory).
      Searched : Files.UI_Types.Search_Scope := Files.UI_Types.Filter_Here;
      --  The helper does not search again after acting, the window reads
      --  its results again itself: they are a stopped search's, or a
      --  content search's, which may take minutes (Refresh's Shown_Only).
      Leave_Results : Boolean := False;
      Selected : Files.Items.Item_Vectors.Vector;
      Settings : Files.Settings.Settings_Model;
      Context_Revision : Natural;
      View_Incarnation : Natural;
      --  For an Undo, the Sequence of the entry it takes (the window's
      --  newest); 0 otherwise.
      Undo_Sequence    : Natural;
      --  Whether the helper is handed a password (Helper_Modes.Given_Secret).
      Has_Password     : Boolean := False;
      --  The one file or folder to extract, or the archive to add to (Start).
      Entry_Name       : Files.Types.UString;
   end record;

   type Outcome is record
      Kind      : Operation_Kind;
      Recent    : Boolean := False;
      Result    : Files.Operation_Results.Operation_Result;
      Items     : Files.Items.Item_Vectors.Vector;
      --  The item the helper's model selected after the operation: its
      --  name, and its full path, which is what the window selects by
      --  (search results may list two items of one name).
      Selection : Files.Types.UString;
      Selection_Path : Files.Types.UString;
      --  Whose search results Items are (Request.Searched), or Filter_Here
      --  for a folder's listing.
      Searched  : Files.UI_Types.Search_Scope := Files.UI_Types.Filter_Here;
      Visible_Error : Files.Types.UString;
      --  The {path} the error's message names, and the second message
      --  said beside it (Files.Model.Set_Error_Notice), as the helper's
      --  model held them: "" when it has none.
      Visible_Error_Path : Files.Types.UString;
      Visible_Notice     : Files.Types.UString;
      Signature : Files.File_System_Types.Directory_Signature;
      --  The renames, moves and removals the helper made (Note_Path_Move),
      --  for the window's labels and favorites to follow.
      Moves     : Files.Types.Path_Move_Vectors.Vector;
   end record;

   --  @param Path The request file.
   --  @return The request, validated.
   function Read_Request (Path : String) return Request;

   --  @param Stream Where the helper writes its result.
   --  @param Done What it did.
   procedure Write_Outcome
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Done   : Outcome);

   --  @param Path The result file.
   --  @return What the helper did, validated.
   function Read_Outcome (Path : String) return Outcome;
end Files.Job_Drivers.Operation;

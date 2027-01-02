with Files.File_System;
with Files.File_System.Permissions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Files.IO.Fs_Primitives;
with Files.Undo.Payloads;
with Hostkit.Metadata;
with Hostkit;
with Files.Operations.Support;
with Files.Operations.Undo_Recording;
with Files.Model.Selection;
with Files.Undo.History;

package body Files.Operations.Metadata is

   use Ada.Strings.Unbounded;
   use type Files.Undo.History.Undo_Action_Kind;
   use Files.Operations.Support;
   use Files.Operations.Undo_Recording;

   function Ownership_Text
     (User_Id, Group_Id : Files.Types.Account_Id; User_Name, Group_Name : String)
      return String
   is
     (Files.Undo.Payloads.Ownership_Text
        ((User_Id, Group_Id, To_Unbounded_String (User_Name), To_Unbounded_String (Group_Name))));

   use all type Files.Model.Selection.Editable_Metadata;

   --  Whether the selection's What may be edited, by Model.Selection's one
   --  rule (the info pane offers its editors by it too), asked of the host
   --  itself: Operation_Success, or Disabled saying why not -- nothing or
   --  several selected, the pending create row, the trash, a host that
   --  cannot, or an item whose What was not read.
   function Metadata_Refusal
     (Model : in out Files.Model.Window_Model;
      What  : Files.Model.Selection.Editable_Metadata)
      return Operation_Result
   is
      Reason : constant Files.Model.Selection.Metadata_Refusal :=
        Files.Model.Selection.Metadata_Refusal_Of
          (Model, What,
           Host_Supports =>
             (case What is
                 when Ownership_Metadata   => Files.File_System.Permissions.Supports_Ownership,
                 when Permissions_Metadata => Files.File_System.Permissions.Supports_Permissions));
   begin
      case Reason is
         when Files.Model.Selection.Metadata_Not_Refused =>
            return (Status => Operation_Success, others => <>);
         when Files.Model.Selection.Metadata_None_Selected =>
            return Disabled (Model, "error.selection.empty");
         when Files.Model.Selection.Metadata_Several_Selected =>
            return Disabled (Model, "error.metadata.single");
         when Files.Model.Selection.Metadata_Create_Pending =>
            return Disabled (Model, "error.create.pending");
         when Files.Model.Selection.Metadata_In_Trash =>
            return Disabled (Model, "error.command.trash_view");
         when Files.Model.Selection.Metadata_Host_Unsupported =>
            return Disabled
              (Model,
               (case What is
                   when Ownership_Metadata   => "error.ownership.unsupported",
                   when Permissions_Metadata => "error.permissions.unsupported"));
         when Files.Model.Selection.Metadata_Unread =>
            return Disabled
              (Model,
               (case What is
                   when Ownership_Metadata   => "error.ownership.unavailable",
                   when Permissions_Metadata => "error.permissions.unavailable"));
      end case;
   end Metadata_Refusal;

   --  What a permission or ownership change on Path does once it is made:
   --  record its undo (Old_Text back, New_Text forward, the file's identity
   --  as provenance), reload the folder and clear the error, or say that its
   --  Undo is missing.
   function Finish_Attribute_Change
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Kind     : Files.Undo.History.Undo_Action_Kind;
      Path     : String;
      Identity : Files.Types.UString;
      Old_Text : String;
      New_Text : String)
      return Operation_Result
   is
      Undo : constant Undo_Outcome :=
        Record_Undo
          (Model, Kind,
           Published
             (Files.Undo.History.Undo_Item_Vectors.To_Vector
                ((From          => To_Unbounded_String (Path),
                  To            => To_Unbounded_String (Old_Text),
                  Forward       => To_Unbounded_String (New_Text),
                  Identity      => Identity,
                  Tree_Revision => Null_Unbounded_String), 1)));
   begin
      --  By its full path: search results may list another item of the
      --  same name, and the first of those is not this one. A change whose
      --  Undo could not be recorded says so.
      return Reload_Then_Succeed
        (Model, Settings, Path,
         Error_Key   => Undo_Notice (Undo),
         Select_Name => Files.Model.Selection.Selected_Name (Model), Select_Path => Path);
   end Finish_Attribute_Change;

   function Toggle_Permission_Bit
     (Model    : in out Files.Model.Window_Model;
      Bit      : Natural;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   function Set_Ownership_For
     (Model    : in out Files.Model.Window_Model;
      User_Id  : Files.Types.Account_Id;
      Group_Id : Files.Types.Account_Id;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   procedure Focus_Ownership_Input
     (Model         : in out Files.Model.Window_Model;
      Editing_Group : Boolean)
   is separate;

   function Commit_Ownership_Input
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   function Set_Permissions_For
     (Model    : in out Files.Model.Window_Model;
      New_Mode : Natural;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   function Set_Modified_Time
     (Model    : in out Files.Model.Window_Model;
      Modified : Ada.Calendar.Time;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   function Set_Tree_Permissions
     (Model    : in out Files.Model.Window_Model;
      Mode     : Natural;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

end Files.Operations.Metadata;

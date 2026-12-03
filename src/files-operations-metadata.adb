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

   --  The selection's What is editable by Model.Selection's one rule (the
   --  info pane offers its editors by it too), asked of the host itself.
   function Metadata_Editable_Selection
     (Model : Files.Model.Window_Model;
      What  : Files.Model.Selection.Editable_Metadata)
      return Boolean
   is (Files.Model.Selection.Metadata_Editable
         (Model, What,
          Host_Supports =>
            (case What is
                when Ownership_Metadata   => Files.File_System.Permissions.Supports_Ownership,
                when Permissions_Metadata => Files.File_System.Permissions.Supports_Permissions)));

   function Permissions_Editable_Selection
     (Model : Files.Model.Window_Model)
      return Boolean
   is (Metadata_Editable_Selection (Model, Permissions_Metadata));

   --  What a permission or ownership change on Path does once it is made:
   --  record its undo (Old_Text back, New_Text forward, the file's identity
   --  as provenance), reload the folder and clear the error.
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
   begin
      Record_Undo
        (Model, Kind,
         Published
           (Files.Undo.History.Undo_Item_Vectors.To_Vector
              ((From          => To_Unbounded_String (Path),
                To            => To_Unbounded_String (Old_Text),
                Forward       => To_Unbounded_String (New_Text),
                Identity      => Identity,
                Tree_Revision => Null_Unbounded_String), 1)));
      declare
         Reload : constant Operation_Result :=
           --  By its full path: search results may list another item of
           --  the same name, and the first of those is not this one.
           Reload_Saying
             (Model, Settings, "",
              Select_Name => Files.Model.Selection.Selected_Name (Model), Select_Path => Path);
      begin
         if Reload.Status /= Operation_Success then
            return Reload;
         end if;
      end;
      return Make_Result (Operation_Success, Path => Path);
   end Finish_Attribute_Change;

   function Ownership_Editable_Selection
     (Model : Files.Model.Window_Model)
      return Boolean
   is (Metadata_Editable_Selection (Model, Ownership_Metadata));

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

end Files.Operations.Metadata;

with Ada.Strings.Fixed;
with Files.File_System.Trash;
with Files.File_Types;
with Files.Images.Encoding;
with Files.File_System;
with Files.Model.Recent;
with Files.File_System.Thumbnails;
with Ada.Strings.Unbounded;
with Files.IO.Fs_Primitives;
with Files.Jobs.Context;
with Hostkit;
with Hostkit.Fs;
with Files.Operations.Support;
with Files.Leaf_Names;
with Files.Name_Parts;
with Files.Diagnostics;
with Files.Jobs.Copy_Context;
with Files.File_Identities;
with Files.Operations.Undo_Recording;
with Files.Model.Rename;
with Files.Model.Selection;
with Files.Undo.History;
with Files.Undo.Payloads;

package body Files.Operations.Editing is

   use Ada.Strings.Unbounded;
   use type Files.File_System.Thumbnails.Thumbnail_Status;
   use type Files.Types.Item_Kind;
   use type Files.Undo.History.Undo_Action_Kind;
   use Files.Operations.Support;
   use Files.Operations.Undo_Recording;

   function Create_Links
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Hard     : Boolean)
      return Operation_Result
   is separate;

   --  Copy every selected item under a free name of its own, as one undo:
   --  beside it, or into the folder Into, told apart by Marker.
   function Copy_Selected
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Error_Key : String;
      Into      : String;
      Marker    : not null access function (Attempt : Natural) return String)
      return Operation_Result
   is separate;

   --  The " (copy)" / " (copy N)" marker: a fixed, unlocalized file name.
   function Copy_Marker (Attempt : Natural) return String is (Files.Leaf_Names.Counted_Marker ("copy", Attempt));

   function Duplicate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Copy_Selected (Model, Settings, "error.duplicate.failed", Into => "", Marker => Copy_Marker'Access));

   function Create_From_Template
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is
     (Copy_Selected
        (Model, Settings, "error.template.failed", Into => Files.Model.Current_Path (Model),
         Marker => Files.Leaf_Names.Spaced_Number'Access));

   function Create_Symlink_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is separate;

   function Create_Hardlink_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result is separate;

   function Commit_Create_File
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   procedure Begin_Create_Item
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Folder   : Boolean) is separate;

   function Commit_Rename
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   function Rotate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Turns    : Files.Images.Turning.Quarter_Turns)
      return Operation_Result
   is separate;

   function Copy_Pictures
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Size     : Files.Prompts.Picture_Size;
      Format   : Picture_Target;
      Crop     : Files.Prompts.Crop_Area := (others => <>))
      return Operation_Result
   is separate;

   function Join_PDFs
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

   function Take_Pages
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Choice   : Files.Prompts.Page_Choice)
      return Operation_Result
   is separate;

   function Set_Sound_Detail
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Field    : Files.Media_Facts.Sound_Field;
      Value    : String)
      return Operation_Result
   is separate;

   function Generate_Selected_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result
   is separate;

end Files.Operations.Editing;

with Files.Model.Recent;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Files.IO.Fs_Primitives;
with Files.Jobs.Context;
with Hostkit.Metadata;
with Hostkit;
with Hostkit.Fs;
with Zlib;
with Files.Operations.Support;
with Files.Leaf_Names;
with Files.Name_Parts;
with Files.File_Types;
with Files.Diagnostics;
with Files.Operations.Undo_Recording;
with Files.Operations.Archives.Writing;
with Files.Model.Selection;
with Files.Undo.History;

package body Files.Operations.Archives is

   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;
   use type Ada.Directories.File_Kind;
   use type Files.Undo.History.Undo_Action_Kind;
   use type Zlib.Status_Code;
   use Files.Operations.Support;
   use Files.Operations.Undo_Recording;

   function Archive_Work_Cancelled (Archive : String; Point : Archive_Point) return Boolean is
      Hook : constant Archive_Hook := During_Archive_Work;
   begin
      if Hook /= null then
         Hook (Archive, Point);
      end if;
      return Files.Jobs.Context.Cancelled;
   end Archive_Work_Cancelled;

   --  The format a name's ending stands for; Known is False for one this
   --  unit does not write.
   procedure Find_Format (Name : String; Format : out Archive_Format; Known : out Boolean) is
      Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
      Is_Tar    : constant Boolean :=
        Files.File_Types.Normalized_Extension_Of (Files.Name_Parts.Stem_Of (Name)) = "tar";
   begin
      Known := True;
      Format := Zip_Archive;
      if Extension = "zip" then
         null;
      elsif Extension = "7z" then
         Format := Seven_Zip_Archive;
      elsif Extension = "tar" then
         Format := Plain_Tar_Archive;
      elsif Extension = "tgz" or else (Is_Tar and then Extension = "gz") then
         Format := Tar_Gzip_Archive;
      elsif Extension = "tzst" or else (Is_Tar and then Extension = "zst") then
         Format := Tar_Zstandard_Archive;
      elsif Extension = "txz" or else (Is_Tar and then Extension = "xz") then
         Format := Tar_Xz_Archive;
      else
         Known := False;
      end if;
   end Find_Format;

   function Can_Be_Added_To (Name : String) return Boolean is
      Format : Archive_Format;
   begin
      return Known : Boolean do
         Find_Format (Name, Format, Known);
      end return;
   end Can_Be_Added_To;

   function Pack_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Archive_Format;
      Password : String;
      Into     : String)
      return Operation_Result
   is separate;

   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Archive_Format;
      Password : String := "")
      return Operation_Result is
     (Pack_Selected (Model, Settings, Format, Password, Into => ""));

   function Add_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Archive  : String)
      return Operation_Result
   is
      Format : Archive_Format;
      Known  : Boolean;
   begin
      Find_Format (Files.Name_Parts.Leaf_Of (Archive), Format, Known);
      return
        (if Known then Pack_Selected (Model, Settings, Format, Password => "", Into => Archive)
         else Failed (Model, "error.add_archive.failed", Archive));
   end Add_Selected;

   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Password : String := "";
      Entry_Name : String := "")
      return Operation_Result
   is separate;

end Files.Operations.Archives;

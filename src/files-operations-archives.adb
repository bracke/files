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

   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Archive_Format)
      return Operation_Result
   is separate;

   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Password : String := "";
      Entry_Name : String := "")
      return Operation_Result
   is separate;

end Files.Operations.Archives;

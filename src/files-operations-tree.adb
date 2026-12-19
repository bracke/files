with Ada.Strings.Unbounded;
with Files.IO.Fs_Primitives;
with Files.Diagnostics;

package body Files.Operations.Tree is

   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   function Favorite_Is_Gone (Path : String) return Boolean is
      Parent : constant String := (if Path = "" then "" else Files.IO.Fs_Primitives.Parent_Directory (Path));
   begin
      return Parent /= ""
        and then Files.IO.Fs_Primitives.Entry_Is_Absent (Path)
        and then Files.IO.Fs_Primitives.Directory_Exists (Parent);
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Operations");
         return False;
   end Favorite_Is_Gone;

   function Root_Entries_With_Favorites
     (Settings : Files.Settings.Settings_Model)
      return Files.File_System_Types.Root_Entry_Vectors.Vector
   is separate;

   procedure Seed_Tree
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
   is separate;

   procedure Load_Tree_Children
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Node_Index : Positive)
   is separate;

   procedure Apply_Tree_Children
     (Model      : in out Files.Model.Window_Model;
      Node_Index : Positive;
      Load       : Files.File_System.Directory_Load_Result)
   is separate;

   function Classify_Favorite (Path : String) return Favorite_Target is separate;

end Files.Operations.Tree;

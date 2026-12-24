with Files.Model.Tree_Panel;
with Ada.Strings.Unbounded;
with Files.IO.Fs_Primitives;
with Files.Diagnostics;
with Hostkit.Fs;
with Hostkit.Mounts;

package body Files.Operations.Tree is

   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   --  Whether Folder is where a volume not mounted now would leave Path
   --  missing: in a place this host mounts volumes in (/media, /mnt, the
   --  session's shares), with none mounted at or above Folder there. A host
   --  that keeps no mount table cannot tell, and counts as such.
   function Volume_May_Be_Away (Folder : String) return Boolean is

      --  Folder lies in Place, and no volume mounted in Place holds it.
      function Away_In (Place : String) return Boolean is
        (Place /= ""
         and then Hostkit.Fs.Is_Same_Or_Inside (Folder, Place)
         and then not (for some Mount of Hostkit.Mounts.Table =>
                         To_String (Mount.Mount_Point) /= Place
                         and then Hostkit.Fs.Is_Same_Or_Inside (To_String (Mount.Mount_Point), Place)
                         and then Hostkit.Fs.Is_Same_Or_Inside (Folder, To_String (Mount.Mount_Point))));

      use type Hostkit.Fs.User_Place_Kind;
      use type Hostkit.Mounts.Volume_Place_Kind;
   begin
      return (for some Place of Hostkit.Mounts.Volume_Places =>
                Place.Kind /= Hostkit.Mounts.Drive_Root and then Away_In (To_String (Place.Path)))
        or else (for some Place of Hostkit.Fs.User_Places =>
                   Place.Kind = Hostkit.Fs.Desktop_Mounts_Parent and then Away_In (To_String (Place.Path)));
   end Volume_May_Be_Away;

   --  Whether nothing is in Folder, as in the mount point of a volume that
   --  is not mounted, wherever the user keeps it.
   function Is_Empty_Folder (Folder : String) return Boolean is
      Any : Boolean := False;

      procedure Note (Name : String; Stop : in out Boolean) is
         pragma Unreferenced (Name);
      begin
         Any := True;
         Stop := True;
      end Note;
   begin
      Files.IO.Fs_Primitives.For_Each_Name (Folder, Note'Access);
      return not Any;
   end Is_Empty_Folder;

   function Favorite_Is_Gone (Path : String) return Boolean is
      Parent : constant String := (if Path = "" then "" else Files.IO.Fs_Primitives.Parent_Directory (Path));
   begin
      return Parent /= ""
        and then Files.IO.Fs_Primitives.Entry_Is_Absent (Path)
        and then Files.IO.Fs_Primitives.Directory_Exists (Parent)
        and then not Is_Empty_Folder (Parent)
        and then not Volume_May_Be_Away (Parent);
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

   procedure Reread_Open_Folders
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
   is
      --  A read done here (not in the background) attaches new nodes past
      --  the count: none of them is expanded yet.
      Count : constant Natural := Files.Model.Tree_Panel.Node_Count (Model);
   begin
      for Index in 1 .. Count loop
         if Files.Model.Tree_Panel.Node_Is_Attached (Model, Index)
           and then Files.Model.Tree_Panel.Node_Is_Expanded (Model, Index)
         then
            Load_Tree_Children (Model, Settings, Index);
         end if;
      end loop;
   end Reread_Open_Folders;

   procedure Open_In_Place
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Path     : String)
   is separate;

   function Classify_Favorite (Path : String) return Favorite_Target is separate;

end Files.Operations.Tree;

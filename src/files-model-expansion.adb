with Ada.Strings.Unbounded;
with Files.Model.Support;
with Files.Preference_Types;

package body Files.Model.Expansion is

   use Ada.Strings.Unbounded;
   use type Files.Preference_Types.View_Mode;
   use type Files.Preference_Types.Group_Mode;

   function Allowed (Model : Window_Model) return Boolean is
     (Model.View_Value = Files.Preference_Types.Details
      and then Model.Grouping.Mode = Files.Preference_Types.No_Grouping
      and then not Model.Recent_View_Active
      and then not Model.Search_Results_Active
      and then not Model.Current_Is_Trash_Value);

   function Is_Expanded (Model : Window_Model; Path : String) return Boolean is
     (Model.Expanded.Contains (To_Unbounded_String (Path)));

   function Expanded_Paths (Model : Window_Model) return Files.Types.String_Vectors.Vector is
   begin
      return Result : Files.Types.String_Vectors.Vector do
         for Position in Model.Expanded.Iterate loop
            Result.Append (Expansion_Maps.Key (Position));
         end loop;
      end return;
   end Expanded_Paths;

   --  Whether Path is Folder or lies inside it.
   function Within (Path : UString; Folder : String) return Boolean is
      Text : constant String := To_String (Path);
   begin
      return Text = Folder
        or else (Text'Length > Folder'Length
                 and then Text (Text'First .. Text'First + Folder'Length - 1) = Folder
                 and then Text (Text'First + Folder'Length) in '/' | '\');
   end Within;

   --  Drop Path and every open folder inside it from the open folders.
   procedure Drop (Model : in out Window_Model; Path : String) is
      Gone : Files.Types.String_Vectors.Vector;
   begin
      for Position in Model.Expanded.Iterate loop
         if Within (Expansion_Maps.Key (Position), Path) then
            Gone.Append (Expansion_Maps.Key (Position));
         end if;
      end loop;
      for Key of Gone loop
         Model.Expanded.Delete (Key);
      end loop;
   end Drop;

   procedure Expand
     (Model   : in out Window_Model;
      Path    : String;
      Items   : Files.Items.Item_Vectors.Vector;
      Classes : Files.File_Types.Classification;
      Options : Files.Types.Listing_Options) is
   begin
      if not Allowed (Model) then
         return;
      end if;
      Model.Expanded.Include (To_Unbounded_String (Path), Items);
      Model.Expansion_Classes := Classes;
      Model.Expansion_Options := Options;
      Rebuild_Tree (Model);
   end Expand;

   procedure Collapse (Model : in out Window_Model; Path : String) is
      Selected : constant Files.Types.String_Vectors.Vector := Support.Selected_Paths (Model);
      Inside   : Boolean := False;
   begin
      if not Model.Expanded.Contains (To_Unbounded_String (Path)) then
         return;
      end if;
      for Item_Path of Selected loop
         Inside := Inside or else (Within (Item_Path, Path) and then To_String (Item_Path) /= Path);
      end loop;
      Drop (Model, Path);
      Rebuild_Tree (Model);
      if Inside then
         --  What was selected inside went with it: the folder takes the
         --  selection, as in a tree.
         Support.Restore_Selection
           (Model, Files.Types.String_Vectors.To_Vector (To_Unbounded_String (Path), 1), Path);
      end if;
   end Collapse;

   procedure Note_Listed
     (Model : in out Window_Model;
      Path  : String;
      Items : Files.Items.Item_Vectors.Vector)
   is
      Key : constant UString := To_Unbounded_String (Path);
   begin
      if Model.Expanded.Contains (Key) then
         Model.Expanded.Replace (Key, Items);
      end if;
   end Note_Listed;

   procedure Forget (Model : in out Window_Model; Path : String) is
   begin
      Drop (Model, Path);
   end Forget;

   procedure Forget_All (Model : in out Window_Model) is
   begin
      Model.Expanded.Clear;
   end Forget_All;

   function Classes (Model : Window_Model) return Files.File_Types.Classification is
     (Model.Expansion_Classes);

   function Options (Model : Window_Model) return Files.Types.Listing_Options is
     (Model.Expansion_Options);

end Files.Model.Expansion;

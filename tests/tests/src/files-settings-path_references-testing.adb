with Ada.Strings.Unbounded;

package body Files.Settings.Path_References.Testing is

   procedure Simulate_Folding_Host (Fold : Boolean) is
   begin
      Folds_Paths := Fold or else Hostkit.Host."=" (Hostkit.Host.Current, Hostkit.Host.Windows);
   end Simulate_Folding_Host;

   procedure Set_Label
     (Settings : in out Settings_Model;
      Path     : String;
      Label    : Files.Preference_Types.Color_Label) renames Files.Settings.Path_References.Set_Label;

   procedure Add_Favorite
     (Settings : in out Settings_Model;
      Path     : String) renames Files.Settings.Path_References.Add_Favorite;

   procedure Move_Path_References
     (Settings : in out Settings_Model;
      From     : String;
      To       : String;
      Changed  : out Boolean) is
   begin
      Follow_Path_Moves
        (Settings,
         Files.Types.Path_Move_Vectors.To_Vector
           ((From => Ada.Strings.Unbounded.To_Unbounded_String (From),
             To   => Ada.Strings.Unbounded.To_Unbounded_String (To),
             Kind => Files.Types.Moved),
            1),
         Changed);
   end Move_Path_References;

   procedure Forget_Path_References
     (Settings : in out Settings_Model;
      Path     : String;
      Changed  : out Boolean) is
   begin
      Follow_Path_Moves
        (Settings,
         Files.Types.Path_Move_Vectors.To_Vector
           ((From => Ada.Strings.Unbounded.To_Unbounded_String (Path),
             To   => Ada.Strings.Unbounded.Null_Unbounded_String,
             Kind => Files.Types.Removed),
            1),
         Changed);
   end Forget_Path_References;

   function Label_Of
     (Settings : Settings_Model;
      Path     : String)
      return Files.Preference_Types.Color_Label renames Files.Settings.Path_References.Label_Of;

end Files.Settings.Path_References.Testing;

with Files.Settings.Path_References;

package body Files.Application.Settings_Keys is

   --  The scalar settings a snapshot shows, as Settings has them.
   function Shown_Of (Settings : Files.Settings.Settings_Model) return Shown_Settings is
     ((Show_File_Extensions => Settings.Show_File_Extensions,
       Show_Used_Space      => Settings.Show_Used_Space,
       Show_Space_Bar       => Settings.Show_Space_Bar,
       Show_Item_Totals     => Settings.Show_Item_Totals,
       Theme                => Settings.Theme,
       Syntax_Theme         => Settings.Syntax_Theme,
       Icon_Theme           => Settings.Icon_Theme,
       Column_Visible       => Settings.Column_Visible,
       Column_Widths        => Settings.Column_Widths,
       Column_Order         => Settings.Column_Order,
       Group_By             => Settings.Group_By,
       Icon_Zoom            => Settings.Icon_Zoom));

   function Snapshot_Settings_Key_Of
     (Settings : Files.Settings.Settings_Model)
      return Snapshot_Settings_Key is
     ((Shown          => Shown_Of (Settings),
       Favorite_Paths => Files.Settings.Path_References.Favorite_Paths (Settings),
       Labels         => Files.Settings.Path_References.Path_Labels (Settings),
       Path_Stamp     => Files.Settings.Path_References.Path_Stamp (Settings)));

   procedure Update_Key
     (Key      : in out Snapshot_Settings_Key;
      Settings : Files.Settings.Settings_Model) is
   begin
      Key.Shown := Shown_Of (Settings);
      if not Same_Path_References (Settings, Key) then
         Key.Favorite_Paths := Files.Settings.Path_References.Favorite_Paths (Settings);
         Key.Labels := Files.Settings.Path_References.Path_Labels (Settings);
      end if;
      Key.Path_Stamp := Files.Settings.Path_References.Path_Stamp (Settings);
   end Update_Key;

   function Same_Snapshot_Settings
     (Settings : Files.Settings.Settings_Model;
      Key      : Snapshot_Settings_Key)
      return Boolean is
   begin
      --  The scalars as one value, the favorites and labels in place:
      --  building a key copies them, and this is asked on every frame.
      return Same_Row_Settings (Settings, Key)
        and then Shown_Of (Settings) = Key.Shown
        and then Same_Path_References (Settings, Key);
   end Same_Snapshot_Settings;

   function Same_Row_Settings
     (Settings : Files.Settings.Settings_Model;
      Key      : Snapshot_Settings_Key)
      return Boolean is
     (Files.Preference_Types."=" (Settings.Group_By, Key.Shown.Group_By)
      --  Grouped by label, a label moves its row between bands.
      and then (Files.Preference_Types."/=" (Settings.Group_By, Files.Preference_Types.Group_By_Label)
                or else Same_Path_References (Settings, Key)));

   function Same_Path_References
     (Settings : Files.Settings.Settings_Model;
      Key      : Snapshot_Settings_Key)
      return Boolean is
     (Files.Settings.Path_References.Path_Stamp (Settings) = Key.Path_Stamp
      or else (Files.Settings.Path_References.Same_Favorites (Settings, Key.Favorite_Paths)
               and then Files.Settings.Path_References.Same_Labels (Settings, Key.Labels)));

end Files.Application.Settings_Keys;

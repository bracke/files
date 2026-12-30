with Files.Localization;
with Files.Text_Case;

package body Files.Label_Names is

   function Name_Key (Label : Files.Preference_Types.Color_Label) return String is
     (case Label is
         when Files.Preference_Types.No_Label => "label.color.none",
         when Files.Preference_Types.Red      => "label.color.red",
         when Files.Preference_Types.Orange   => "label.color.orange",
         when Files.Preference_Types.Yellow   => "label.color.yellow",
         when Files.Preference_Types.Green    => "label.color.green",
         when Files.Preference_Types.Blue     => "label.color.blue",
         when Files.Preference_Types.Purple   => "label.color.purple",
         when Files.Preference_Types.Gray     => "label.color.gray");

   function Named (Word : String) return Files.Preference_Types.Color_Label is
      Wanted : constant String := Files.Text_Case.Fold_Case (Word);
   begin
      for Label in Files.Preference_Types.Real_Color_Label loop
         if Wanted = Files.Text_Case.To_Lower_Ascii (Label'Image)
           or else Wanted = Files.Text_Case.Fold_Case (Files.Localization.Text (Name_Key (Label)))
         then
            return Label;
         end if;
      end loop;
      return (if Wanted = "grey" then Files.Preference_Types.Gray else Files.Preference_Types.No_Label);
   end Named;

end Files.Label_Names;

with Files.Filter_Terms;
with Files.Model.Filtering;
with Files.Model.Quick_Look;
separate (Files.Controller)
   function Accept_Regexp
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is
      Expression : constant String := To_String (Files.Model.Regexp_Helper.Draft_Of (Model).Expression);
      Choice     : Files.Filter_Terms.Choices := Files.Model.Filtering.Choices_Of (Model);
   begin
      Files.Model.Regexp_Helper.Close (Model);
      if Files.Model.Quick_Look.Is_Searchable (Model) then
         Files.Model.Quick_Look.Set_Search_Text (Model, Expression);
         Files.Model.Quick_Look.Set_Search_Pattern (Model, On => True);
         Files.Model.Quick_Look.Focus_Search (Model);
         return Make_Result (Controller_Text_Updated);
      end if;
      Files.Model.Filtering.Set_Filter (Model, Expression);
      if not Choice.Pattern then
         Choice.Pattern := True;
         return Choose_Search (Model, Settings, Choice);
      end if;
      --  The switch is on already: as Enter in the filter.
      Files.Model.Focus_Filter_Input (Model);
      return Commit_Focused_Text (Model, Settings, Guikit.Input.No_Modifiers);
   end Accept_Regexp;

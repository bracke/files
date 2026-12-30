with Files.Filter_Terms;
with Files.Model.Filtering;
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
      Files.Model.Filtering.Set_Filter (Model, Expression);
      if not Choice.Pattern then
         Choice.Pattern := True;
         return Choose_Search (Model, Settings, Choice);
      end if;
      --  The switch is on already: as Enter in the filter.
      Files.Model.Focus_Filter_Input (Model);
      return Commit_Focused_Text (Model, Settings, Guikit.Input.No_Modifiers);
   end Accept_Regexp;

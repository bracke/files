with Files.Filter_Terms;
with Files.Model.Filtering;
with Files.Model.Search_Bar;
with Files.Overlays.Regexp_Helper;
separate (Files.Controller)
   function Handle_Search_Control
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Which    : Files.Search_Bar.Control)
      return Controller_Result
   is
      Choice : Files.Filter_Terms.Choices := Files.Model.Filtering.Choices_Of (Model);
   begin
      if not Files.Model.Search_Bar.Is_Open (Model) or else Files.Model.Input_Owning_Overlay_Is_Open (Model) then
         return Make_Result (Controller_Ignored);
      end if;
      case Which is
         when Files.Search_Bar.Menu           =>
            Files.Model.Search_Bar.Open_Menu (Model, Which);
            return Make_Result (Controller_Text_Updated);
         when Files.Search_Bar.Pattern_Switch =>
            Choice.Pattern := not Choice.Pattern;
            return Choose_Search (Model, Settings, Choice);
         when Files.Search_Bar.Pattern_Helper =>
            Files.Overlays.Regexp_Helper.Open
              (Model, Files.Model.Filtering.Filter_Text (Model), Is_Expression => Choice.Pattern);
            return Make_Result (Controller_Text_Updated);
         when Files.Search_Bar.Save_Button    =>
            return Execute_Non_Settings_Command
              (Files.Commands.Save_Search_Command, Model, Settings, Guikit.Input.No_Modifiers);
         when Files.Search_Bar.Reset_Button   =>
            return Execute_Non_Settings_Command
              (Files.Commands.Clear_Filter_Command, Model, Settings, Guikit.Input.No_Modifiers);
      end case;
   end Handle_Search_Control;

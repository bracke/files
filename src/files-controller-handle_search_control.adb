with Files.Filter_Terms;
with Files.Model.Filtering;
with Files.Model.Quick_Look;
with Files.Model.Search_Bar;
with Files.Overlays.Regexp_Helper;
separate (Files.Controller)
   function Handle_Search_Control
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Which    : Files.Search_Bar.Control)
      return Controller_Result
   is
      use type Files.Search_Bar.Control;
      use type Files.UI_Types.Input_Overlay;
      Top    : Files.UI_Types.Input_Overlay;
      Choice : Files.Filter_Terms.Choices := Files.Model.Filtering.Choices_Of (Model);
   begin
      --  A preview's search has the switch and the helper alone.
      if Files.Model.Topmost_Overlay (Model, Top)
        and then Top = Files.UI_Types.Quick_Look_Overlay
        and then Files.Model.Quick_Look.Is_Searchable (Model)
        and then Which in Files.Search_Bar.Pattern_Switch | Files.Search_Bar.Pattern_Helper
      then
         if Which = Files.Search_Bar.Pattern_Switch then
            Files.Model.Quick_Look.Set_Search_Pattern
              (Model, On => not Files.Model.Quick_Look.Searches_Pattern (Model));
            Files.Model.Quick_Look.Focus_Search (Model);
         else
            Files.Model.Quick_Look.Focus_Search (Model);
            Files.Overlays.Regexp_Helper.Open
              (Model, Files.Model.Quick_Look.Search_Text (Model),
               Is_Expression => Files.Model.Quick_Look.Searches_Pattern (Model));
         end if;
         return Make_Result (Controller_Text_Updated);
      end if;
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

separate (Files.Model)
procedure Focus_Filter_Input
  (Model : in out Window_Model) is
begin
   Touch_Header (Model);
   Reset_Type_Ahead (Model);
   Model.Focus_Value := Files.UI_Types.Focus_Filter_Input;
   Model.Tree_Panel.Keyboard := False;
   Model.Search_Bar.Keyboard := False;
   Guikit.Text_Fields.Place_Caret (Model.Filter, Length (Model.Filter.Text));
   Clear_Root_Selector_State (Model);
   Hide_Command_Palette (Model);
end Focus_Filter_Input;

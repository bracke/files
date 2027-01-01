separate (Files.Application.Windows)
procedure Forget_Shown_State (Runtime : in out Runtime_Window) is
begin
   Runtime.Frame_Cache_Valid := False;
   Runtime.Shown_Frame_Valid := False;
   Runtime.Palette_Overlay_Built := False;
   Runtime.Settings_Overlay_Built := False;
   Runtime.Regexp_Overlay_Built := False;
   Runtime.Drag_Source_Index := 0;
   Runtime.Drag_Source_Rows := 0;
   Runtime.Drag_Source_Path := Ada.Strings.Unbounded.Null_Unbounded_String;
   Runtime.Scrollbar_Drag_Target := Files.Input_Actions.No_Scroll_Target;
   Runtime.Zoom_Slider_Held := False;
   Runtime.Sound_Slider := Files.Sound_Types.No_Slider;
   Runtime.Column_Resize.Active := False;
   Runtime.Field_Select := Files.UI_Types.Focus_None;
   Runtime.Field_Click := Files.UI_Types.Focus_None;
   Runtime.Preview_Select := False;
   Runtime.Preview_Clicks := 0;
   Runtime.Last_Click_Item := 0;
   Runtime.Last_Click_Path := Ada.Strings.Unbounded.Null_Unbounded_String;
   Runtime.Deferred_Click_Pending := False;
end Forget_Shown_State;

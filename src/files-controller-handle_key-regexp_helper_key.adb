separate (Files.Controller.Handle_Key)
--  The regexp helper takes every key: its form the ones that move between
--  its controls and work them, a text field in it the editing keys, and no
--  other key reaches what the helper covers.
procedure Regexp_Helper_Key (Handled : out Boolean; Result : out Controller_Result) is
begin
   Files.Overlays.Regexp_Helper.Ensure_Listed (Model);
   if Is_Close_Key and then Files.Model.Regexp_Helper.List_Is_Open (Model) then
      --  The list alone; the next press closes the helper.
      Files.Model.Regexp_Helper.Close_List (Model);
      Result := Make_Result (Controller_Text_Updated);
   elsif Files.Model.Regexp_Helper.Handle_Key (Model, Key, Modifiers) then
      Result := Followed_Regexp_Change (Model, Settings);
   elsif Files.Model.Regexp_Helper.In_Text (Model) then
      Editing_Key (Handled, Result);
   else
      Result := Make_Result (Controller_Ignored);
   end if;
   Handled := True;
end Regexp_Helper_Key;

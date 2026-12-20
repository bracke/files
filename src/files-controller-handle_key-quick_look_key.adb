with Files.Quick_Look.Preparation;
with Files.Model.Quick_Look;
separate (Files.Controller.Handle_Key)
--  Quick Look on top owns the keyboard: Space closes it (Escape, as for
--  every overlay, is Top_Overlay_Key's); the grid-navigation keys (arrows,
--  Home/End, Page Up/Down) move the selection underneath -- as they do in
--  the file grid, through the same results -- and re-preview the newly
--  selected item, so the user can flip through files without leaving
--  Quick Look. Over a text preview with more than its panel shows, Page
--  Up, Page Down, Home and End page through the text instead (the arrows
--  still flip through the files). Every other key is swallowed.
procedure Quick_Look_Key (Handled : out Boolean; Result : out Controller_Result) is
   Navigation : constant Files.Input_Actions.Grid_Navigation := Files.Input_Actions.Grid_Navigation_Of (Key);
begin
   Handled := True;
   Result := Make_Result (Controller_Ignored);
   if Modifiers /= Guikit.Input.No_Modifiers then
      return;
   elsif Key = Guikit.Input.Key_Space then
      Files.Model.Quick_Look.Close (Model);
      Result := Successful_Command_Result (Files.Commands.Toggle_Quick_Look_Command);
   elsif Key = Guikit.Input.Key_Return then
      --  Enter is the preview's Open button: the preview gives way to the item.
      Result := Execute_Non_Settings_Command
        (Files.Commands.Open_Selected_Items_Command, Model, Settings, Modifiers);
   elsif Files.Model.Quick_Look.Scrolls (Model)
     and then Navigation.Move in Files.Input_Actions.Grid_First | Files.Input_Actions.Grid_Last
                               | Files.Input_Actions.Grid_Page_Up | Files.Input_Actions.Grid_Page_Down
   then
      declare
         Old : constant Natural := Files.Model.Quick_Look.Scroll_Lines (Model);
      begin
         Files.Model.Quick_Look.Scroll_Page
           (Model,
            (if Navigation.Move = Files.Input_Actions.Grid_First then Files.Model.Quick_Look.To_Top
             elsif Navigation.Move = Files.Input_Actions.Grid_Last then Files.Model.Quick_Look.To_End
             elsif Navigation.Move = Files.Input_Actions.Grid_Page_Up then Files.Model.Quick_Look.Page_Up
             else Files.Model.Quick_Look.Page_Down));
         Result := Changed_Result (Old, Files.Model.Quick_Look.Scroll_Lines (Model));
      end;
   elsif Navigation.Move /= Files.Input_Actions.No_Grid_Move then
      Result := Selection_Result (Model, Navigation);
      if Result.Status = Controller_Selection_Moved then
         Files.Model.Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
      end if;
   end if;
end Quick_Look_Key;

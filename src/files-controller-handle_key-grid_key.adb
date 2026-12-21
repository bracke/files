with Files.Model.Info_Pane;
separate (Files.Controller.Handle_Key)
--  The file grid's own navigation keys, with nothing focused and the
--  settings pane closed: plain Home and End select the first and the last
--  visible item (no modifier, so never Alt+Home = navigate home), and Page
--  Up and Page Down page the selection -- or, with the info pane open,
--  scroll that. The arrows reach the grid as a Selection_Input_Action
--  (Files.Events.Translate_Key), which Shift extends.
procedure Grid_Key (Handled : out Boolean; Result : out Controller_Result) is

   --  How many lines Page Up or Page Down scrolls the info pane.
   Info_Pane_Page_Lines : constant := 10;

   Navigation : constant Files.Input_Actions.Grid_Navigation := Files.Input_Actions.Grid_Navigation_Of (Key);
   Shift_Only : constant Boolean :=
     Modifiers = Guikit.Input.Modifier_Set'[Guikit.Input.Shift_Key => True, others => False];
   Ctrl_Only  : constant Boolean :=
     Modifiers = Guikit.Input.Modifier_Set'[Guikit.Input.Control_Key => True, others => False];
   --  A command bound to the key keeps it (the user may have bound it).
   Unbound    : constant Boolean :=
     Files.Commands.Find_By_Shortcut (Key, Modifiers) = Files.Commands.No_Command;
begin
   Handled := False;
   Result := Make_Result (Controller_Ignored);
   if Files.Model.Focus (Model) /= Files.UI_Types.Focus_None
     or else Files.Model.Settings_Pane.Is_Open (Model)
   then
      return;
   end if;

   --  Shift with Home, End or a page key extends the selection from where
   --  it began, as Shift with an arrow does (Selection_Move_Key).
   if Shift_Only and then Unbound
     and then Navigation.Move not in Files.Input_Actions.No_Grid_Move | Files.Input_Actions.Grid_Step
   then
      declare
         Old_Index : constant Natural := Files.Model.Selection.Selected_Index (Model);
         Old_Count : constant Natural := Files.Model.Selection.Selected_Count (Model);
         Anchor    : constant Natural := Files.Model.Selection.Range_Anchor (Model);
         Moved     : Controller_Result := Selection_Result (Model, Navigation);
         New_Index : constant Natural := Files.Model.Selection.Selected_Index (Model);
      begin
         pragma Unreferenced (Moved);
         Handled := True;
         if Anchor > 0 and then New_Index > 0 then
            Files.Model.Selection.Select_Visible_Range (Model, Positive (Anchor), Positive (New_Index));
         end if;
         Result :=
           Changed_Result
             (Files.Model.Selection.Selected_Index (Model) = Old_Index
                and then Files.Model.Selection.Selected_Count (Model) = Old_Count,
              Controller_Selection_Moved);
      end;
      return;
   end if;

   --  Ctrl moves the keyboard cursor and leaves the selection alone; Ctrl
   --  with Space selects the item there or takes it out.
   if Ctrl_Only and then Unbound
     and then (Key = Guikit.Input.Key_Space or else Navigation.Move /= Files.Input_Actions.No_Grid_Move)
   then
      declare
         use Files.Model.Selection;
         Old_Cursor : constant Natural := Keyboard_Cursor (Model);
         Old_Count  : constant Natural := Selected_Count (Model);
      begin
         Handled := True;
         if Key = Guikit.Input.Key_Space then
            Toggle_At_Cursor (Model);
         else
            Move_Cursor
              (Model,
               (case Navigation.Move is
                   when Files.Input_Actions.Grid_First     => Cursor_First,
                   when Files.Input_Actions.Grid_Last      => Cursor_Last,
                   when Files.Input_Actions.Grid_Page_Up   => Cursor_Page_Up,
                   when Files.Input_Actions.Grid_Page_Down => Cursor_Page_Down,
                   when others                             => Cursor_Step),
               Navigation.Direction,
               Page_Rows (Model));
         end if;
         Result :=
           Changed_Result
             (Keyboard_Cursor (Model) = Old_Cursor and then Selected_Count (Model) = Old_Count,
              Controller_Selection_Moved);
      end;
      return;
   end if;

   if Modifiers /= Guikit.Input.No_Modifiers
     or else Navigation.Move in Files.Input_Actions.No_Grid_Move | Files.Input_Actions.Grid_Step
   then
      return;
   end if;
   Handled := True;
   if Navigation.Move in Files.Input_Actions.Grid_Page_Up | Files.Input_Actions.Grid_Page_Down
     and then Files.Model.Info_Pane.Info_Pane_Is_Open (Model)
   then
      Result := Scroll_Result
        (Model, Files.Input_Actions.Scroll_Info_Pane,
         (if Navigation.Move = Files.Input_Actions.Grid_Page_Up then -Info_Pane_Page_Lines
          else Info_Pane_Page_Lines));
   else
      Result := Selection_Result (Model, Navigation);
   end if;
end Grid_Key;

with Files.Model.Search_Bar;
separate (Files.Controller.Handle_Key)
--  Tab / Shift+Tab cycle keyboard focus around the main-view controls:
--  grid -> path input -> filter -> the search bar's controls (while it is
--  shown) -> folder tree (when open) -> grid, and
--  Shift+Tab reverses. Each field
--  keeps its direct shortcut (Ctrl+L, Ctrl+F, Escape back to the grid); this
--  adds the conventional ring. Only these three focus states take part --
--  rename, palette, settings and ownership focus have their own handling,
--  and the settings pane's Ctrl+Tab is untouched (this ignores Ctrl/Alt).
procedure Focus_Ring_Key (Handled : out Boolean; Result : out Controller_Result) is
   use type Files.Search_Bar.Control;
begin
   Handled := True;
   if Key = Guikit.Input.Key_Tab
     and then not Modifiers (Guikit.Input.Control_Key)
     and then not Modifiers (Guikit.Input.Alt_Key)
     and then Files.Model.Focus (Model) in
       Files.UI_Types.Focus_None
         | Files.UI_Types.Focus_Path_Input
         | Files.UI_Types.Focus_Filter_Input
   then
      declare
         Backward : constant Boolean := Modifiers (Guikit.Input.Shift_Key);
         --  The tree joins the ring only while it is shown and has rows.
         Tree_Takes_Keyboard : constant Boolean :=
           Files.Model.Tree_Panel.Is_Open (Model)
           and then not Files.Model.Tree_Panel.Pick_Is_Active (Model)
           and then not Files.Model.Tree_Panel.Visible_Rows (Model).Is_Empty;

         --  Backwards to what stands before the tree and the items.
         procedure Into_Bar_Or_Filter is
         begin
            if Files.Model.Search_Bar.Is_Open (Model) then
               Files.Model.Search_Bar.Give_Keyboard (Model, Files.Search_Bar.Control'Last);
            else
               Files.Model.Focus_Filter_Input (Model);
            end if;
         end Into_Bar_Or_Filter;
      begin
         case Files.Model.Focus (Model) is
            when Files.UI_Types.Focus_None =>
               if Files.Model.Search_Bar.Has_Keyboard (Model) then
                  declare
                     Which : constant Files.Search_Bar.Control := Files.Model.Search_Bar.Focused (Model);
                  begin
                     if Backward and then Which = Files.Search_Bar.Control'First then
                        Files.Model.Focus_Filter_Input (Model);
                     elsif Backward then
                        Files.Model.Search_Bar.Give_Keyboard (Model, Files.Search_Bar.Control'Pred (Which));
                     elsif Which /= Files.Search_Bar.Control'Last then
                        Files.Model.Search_Bar.Give_Keyboard (Model, Files.Search_Bar.Control'Succ (Which));
                     else
                        Files.Model.Search_Bar.Take_Keyboard (Model);
                        if Tree_Takes_Keyboard then
                           Files.Model.Tree_Panel.Give_Keyboard (Model);
                        end if;
                     end if;
                  end;
               elsif Files.Model.Tree_Panel.Has_Keyboard (Model) then
                  if Backward then
                     Into_Bar_Or_Filter;
                  else
                     Files.Model.Tree_Panel.Take_Keyboard (Model);
                  end if;
               elsif Backward then
                  if Tree_Takes_Keyboard then
                     Files.Model.Tree_Panel.Give_Keyboard (Model);
                  else
                     Into_Bar_Or_Filter;
                  end if;
               else
                  Files.Model.Focus_Path_Input (Model);
               end if;
            when Files.UI_Types.Focus_Path_Input =>
               if Backward then
                  Files.Model.Cancel_Focus_Or_Edit (Model);
               else
                  Files.Model.Focus_Filter_Input (Model);
               end if;
            when Files.UI_Types.Focus_Filter_Input =>
               if Backward then
                  Files.Model.Focus_Path_Input (Model);
               else
                  Files.Model.Cancel_Focus_Or_Edit (Model);
                  if Files.Model.Search_Bar.Is_Open (Model) then
                     Files.Model.Search_Bar.Give_Keyboard (Model, Files.Search_Bar.Control'First);
                  elsif Tree_Takes_Keyboard then
                     Files.Model.Tree_Panel.Give_Keyboard (Model);
                  end if;
               end if;
            when others =>
               null;
         end case;
         Result := Make_Result (Controller_Text_Updated);
         return;
      end;
   end if;
   Handled := False;
   Result := Make_Result (Controller_Ignored);
end Focus_Ring_Key;

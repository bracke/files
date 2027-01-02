with Files.Quick_Look.Preparation;
with Files.Model.Quick_Look;
with Files.Model.Playback;
with Files.Sound_Types;
separate (Files.Controller.Handle_Key)
--  Quick Look on top owns the keyboard: Space closes it (Escape, as for
--  every overlay, is Top_Overlay_Key's); the grid-navigation keys (arrows,
--  Home/End, Page Up/Down) move the selection underneath -- as they do in
--  the file grid, through the same results -- and re-preview the newly
--  selected item, so the user can flip through files without leaving
--  Quick Look. Over a text preview with more than its panel shows, Page
--  Up, Page Down, Home and End page through the text instead (the arrows
--  still flip through the files), and over a document through its pages.
--  In a text or document preview the key bound to the
--  filter goes to its search field, and F3 and Shift+F3 to the next match
--  and the one before; while the field has the keyboard Return and
--  Shift+Return do too, Space is typed, and the keys that edit a field
--  edit it. The keys bound to Copy and Select All copy and select the
--  preview's text, Ctrl+P prints it. P plays a music file or pauses it, Shift
--  with the arrows moves in it and sets its volume. R turns a picture to the
--  right and Shift+R to the left; S shows the folder's pictures one after
--  another (S over a film is its subtitles', over a song whether the next
--  follows; R and H there repeat and shuffle). Every other key is
--  swallowed.
procedure Quick_Look_Key (Handled : out Boolean; Result : out Controller_Result) is
   Searching  : constant Boolean := Files.Model.Focus (Model) = Files.UI_Types.Focus_Preview_Search;
   Plain      : constant Boolean := Modifiers = Guikit.Input.No_Modifiers;
   Shifted    : constant Boolean :=
     Modifiers = Guikit.Input.Modifier_Set'[Guikit.Input.Shift_Key => True, others => False];
   Navigation : constant Files.Input_Actions.Grid_Navigation := Files.Input_Actions.Grid_Navigation_Of (Key);
begin
   --  The search field's own keys first: with nothing selected in it, Copy
   --  is the preview's text's.
   if Searching
     and then Key in Guikit.Input.Key_Backspace | Guikit.Input.Key_Delete | Guikit.Input.Key_Left
                   | Guikit.Input.Key_Right | Guikit.Input.Key_Home | Guikit.Input.Key_End
                   | Guikit.Input.Key_A | Guikit.Input.Key_C | Guikit.Input.Key_X | Guikit.Input.Key_V
   then
      Editing_Key (Handled, Result);
      if Handled then
         return;
      end if;
   end if;
   Handled := True;
   Result := Make_Result (Controller_Ignored);
   if Action.Kind = Files.Input_Actions.Command_Input_Action
     and then Action.Command = Files.Commands.Focus_Filter_Input_Command
   then
      Files.Model.Quick_Look.Focus_Search (Model);
      Result := Make_Result (Controller_Text_Updated);
      return;
   elsif Action.Kind = Files.Input_Actions.Command_Input_Action
     and then (Action.Command = Files.Commands.Copy_Selected_Items_Command
               or else (Action.Command = Files.Commands.Select_All_Command and then not Searching))
     and then Files.Model.Quick_Look.Is_Searchable (Model)
   then
      Result := Execute_Non_Settings_Command (Action.Command, Model, Settings, Modifiers);
      return;
   elsif Key = Guikit.Input.Key_P
     and then Modifiers = Guikit.Input.Modifier_Set'[Guikit.Input.Control_Key => True, others => False]
   then
      Result := Execute_Non_Settings_Command
        (Files.Commands.Print_Preview_Command, Model, Settings, Guikit.Input.No_Modifiers);
      return;
   elsif (Plain or else Shifted) and then Key = Guikit.Input.Key_R and then Files.Model.Quick_Look.Shows_Image (Model)
   then
      Result := Execute_Non_Settings_Command
        ((if Shifted then Files.Commands.Rotate_Left_Command else Files.Commands.Rotate_Right_Command),
         Model, Settings, Guikit.Input.No_Modifiers);
      return;
   elsif Plain and then Key = Guikit.Input.Key_S and then Files.Model.Playback.Has_Play_On (Model) then
      Result := Execute_Non_Settings_Command
        (Files.Commands.Toggle_Play_On_Command, Model, Settings, Modifiers);
      return;
   elsif Plain and then Key in Guikit.Input.Key_R | Guikit.Input.Key_H
     and then Files.Model.Playback.Has_Play_On (Model)
   then
      Result := Execute_Non_Settings_Command
        ((if Key = Guikit.Input.Key_R then Files.Commands.Cycle_Song_Repeat_Command
          else Files.Commands.Toggle_Shuffle_Command),
         Model, Settings, Modifiers);
      return;
   elsif Plain and then Key = Guikit.Input.Key_S and then Files.Model.Playback.Has_Subtitles (Model) then
      Result := Execute_Non_Settings_Command
        (Files.Commands.Toggle_Subtitles_Command, Model, Settings, Modifiers);
      return;
   elsif Plain and then Key = Guikit.Input.Key_S and then Files.Model.Quick_Look.Shows_Image (Model) then
      Result := Execute_Non_Settings_Command
        (Files.Commands.Toggle_Slideshow_Command, Model, Settings, Modifiers);
      return;
   elsif Plain and then Key = Guikit.Input.Key_P and then Files.Model.Playback.Is_Shown (Model) then
      Result := Execute_Non_Settings_Command
        (Files.Commands.Toggle_Preview_Playback_Command, Model, Settings, Modifiers);
      return;
   elsif Shifted and then Files.Model.Playback.Is_Shown (Model)
     and then Key in Guikit.Input.Key_Left | Guikit.Input.Key_Right | Guikit.Input.Key_Up | Guikit.Input.Key_Down
   then
      if Key in Guikit.Input.Key_Left | Guikit.Input.Key_Right then
         Files.Model.Playback.Move_By
           (Model, (if Key = Guikit.Input.Key_Right then 1 else -1) * Files.Model.Playback.Seek_Step);
      else
         Files.Model.Playback.Set_Volume
           (Model,
            Integer'Max
              (0,
               Integer'Min
                 (Files.Sound_Types.Full_Volume,
                  Files.Model.Playback.Volume (Model)
                  + (if Key = Guikit.Input.Key_Up then 1 else -1) * Files.Model.Playback.Volume_Step)));
      end if;
      Result := Make_Result (Controller_Text_Updated);
      return;
   elsif (Plain or else Shifted)
     and then (Key = Guikit.Input.Key_F3 or else (Searching and then Key = Guikit.Input.Key_Return))
   then
      Files.Model.Quick_Look.Step_Search (Model, Forward => Plain);
      Result := Make_Result (Controller_Text_Updated);
      return;
   elsif Searching and then Key = Guikit.Input.Key_Space then
      --  Typed: its character comes on its own.
      return;
   elsif not Plain then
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
         Result :=
           (if Files.Model.Quick_Look.Shows_Pages (Model) then Make_Result (Controller_Text_Updated)
            else Changed_Result (Old, Files.Model.Quick_Look.Scroll_Lines (Model)));
      end;
   elsif Navigation.Move /= Files.Input_Actions.No_Grid_Move then
      Result := Selection_Result (Model, Navigation);
      if Result.Status = Controller_Selection_Moved then
         Files.Model.Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
      end if;
   end if;
end Quick_Look_Key;

with Files.Sound_Types;
with Files.Rendering.Layouts.Search_Bar;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Layouts.Menus;
with Files.Commands.Overlay_Buttons;
with Files.Rendering.Layouts;
separate (Files.Events.Translate_Click)
--  The overlay on top (Files.Rendering.Topmost_Overlay_Position, the order
--  the keyboard and the drawing follow too) takes a click it can use and
--  swallows the rest, so nothing behind it reacts. The sort menu and the
--  tree pick have regions of their own further on.
procedure Overlay_Click (Handled : out Boolean; Result : out Input_Action) is

   Position : constant Natural := Files.Rendering.Topmost_Overlay_Position (Snapshot);

   --  What the top overlay's close button, or a click outside it, runs:
   --  the command the interaction layer admits for it
   --  (Files.Commands.Overlay_Buttons).
   function Dismiss return Input_Action is
     (Command_Action (Files.Commands.Overlay_Buttons.Dismiss_Command (Files.UI_Types.Overlay_Stack (Position))));

   --  The paste-progress overlay is a modal-lite top-most panel: while a long
   --  copy/move runs, a click either hits its Pause or Cancel button or is
   --  swallowed.
   function Progress_Click return Input_Action is
     (case Files.Rendering.Hit.Dialog_Hit_At (Frame, X, Y).Kind is
         when Files.Rendering.Dialog_Hit_Progress_Cancel => Foreground_Job_Cancel_Action,
         when Files.Rendering.Dialog_Hit_Progress_Pause  => Foreground_Job_Pause_Action,
         when others                                     => No_Action);

   --  The paste-conflict dialog consumes every click, either resolving to one
   --  of its controls or being swallowed.
   function Conflict_Click return Input_Action is
   begin
      case Files.Rendering.Hit.Dialog_Hit_At (Frame, X, Y).Kind is
         when Files.Rendering.Dialog_Hit_Replace =>
            return Conflict_Action (Conflict_Button_Replace);
         when Files.Rendering.Dialog_Hit_Skip =>
            return Conflict_Action (Conflict_Button_Skip);
         when Files.Rendering.Dialog_Hit_Rename =>
            return Conflict_Action (Conflict_Button_Rename);
         when Files.Rendering.Dialog_Hit_Cancel | Files.Rendering.Dialog_Hit_Conflict_Close =>
            return Conflict_Action (Conflict_Button_Cancel);
         when Files.Rendering.Dialog_Hit_Apply_All =>
            return Conflict_Action (Conflict_Button_Apply_All);
         when Files.Rendering.Dialog_Hit_None
            | Files.Rendering.Dialog_Hit_Progress_Cancel
            | Files.Rendering.Dialog_Hit_Progress_Pause =>
            return No_Action;
      end case;
   end Conflict_Click;

   --  Quick Look: a click on its close button or anywhere outside the panel
   --  toggles it shut, its Open button opens the previewed item, a press on
   --  text begins to select it, and a click elsewhere inside the panel body is
   --  swallowed.
   function Quick_Look_Click return Input_Action is
      QL : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
        Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
            (Layout, Line_Height, Whole => Snapshot.Preview_Window,
             Sound => Snapshot.Quick_Look.Sound.Shown,
             Switch => Snapshot.Quick_Look.Sound.Switch);
   begin
      --  The bottom bar of a preview's own window: a press on its zoom
      --  slider begins the slider's drag, one beside it does nothing.
      if Snapshot.Preview_Window and then Y >= Guikit.Layout.Saturating_Add (QL.Y, QL.Height) and then Y < Height then
         declare
            Slider : constant Files.Rendering.Layouts.Zoom_Slider_Span :=
              Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bottom_Bar
                (Snapshot.Quick_Look, Width, Line_Height).Slider;
         begin
            return
              (if Within (X, Slider.X, Slider.Width)
               then (Kind => Zoom_Slider_Begin_Input_Action, Origin_X => X, others => <>)
               else No_Action);
         end;
      end if;
      if Close_Button_Hit (QL.Close_Button)
        or else not Files.Rendering.Hit.Contains (X, Y, QL.X, QL.Y, QL.Width, QL.Height)
      then
         return Dismiss;
      end if;
      --  The sound bar: its button, or a press that takes hold of a slider.
      if Files.Rendering.Hit.Contains
        (X, Y, QL.Sound_Bar.Box.X, QL.Sound_Bar.Box.Y, QL.Sound_Bar.Box.Width, QL.Sound_Bar.Box.Height)
      then
         declare
            function On (Box : Files.Rendering.Layouts.Dialogs.Preview_Button_Box) return Boolean is
              (Files.Rendering.Hit.Contains (X, Y, Box.X, Box.Y, Box.Width, Box.Height));
         begin
            return
              (if On (QL.Sound_Bar.Play)
               then Command_Action (Files.Commands.Toggle_Preview_Playback_Command)
               elsif On (QL.Sound_Bar.Switch)
               then Command_Action
                 (if Snapshot.Quick_Look.Sound.Switch in Files.Sound_Types.Play_On_Switch
                  then Files.Commands.Toggle_Play_On_Command else Files.Commands.Toggle_Subtitles_Command)
               elsif On (QL.Sound_Bar.Repeat) then Command_Action (Files.Commands.Cycle_Song_Repeat_Command)
               elsif On (QL.Sound_Bar.Shuffle) then Command_Action (Files.Commands.Toggle_Shuffle_Command)
               elsif On (QL.Sound_Bar.Position) and then Snapshot.Quick_Look.Sound.Length > 0
               then (Kind => Sound_Slider_Begin_Input_Action, Slider => Files.Sound_Types.Position_Slider,
                     Slider_X => X)
               elsif On (QL.Sound_Bar.Volume)
               then (Kind => Sound_Slider_Begin_Input_Action, Slider => Files.Sound_Types.Volume_Slider,
                     Slider_X => X)
               else No_Action);
         end;
      end if;
      --  A preview's scroll bars, a text's or a full-size image's: a press on
      --  a thumb drags it from where it was taken, one elsewhere on the track
      --  brings the thumb's middle there.
      declare
         Bars : constant Files.Rendering.Layouts.Dialogs.Preview_Bars :=
           Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bars (Snapshot.Quick_Look, QL, Layout, Line_Height);
         Down   : Files.Rendering.Layouts.Dialogs.Preview_Bar renames Bars.Down;
         Across : Files.Rendering.Layouts.Dialogs.Preview_Bar renames Bars.Across;
      begin
         if Down.Visible
           and then Files.Rendering.Hit.Contains (X, Y, Down.Track_X, Down.Track_Y, Down.Thickness, Down.Track_Length)
         then
            return Scroll_Drag_Begin_Action
              ((if Down.Of_Text then Scroll_Quick_Look else Scroll_Preview_Down),
               (if Within (Y, Down.Track_Y + Down.Thumb_Offset, Down.Thumb_Length)
                then Y - (Down.Track_Y + Down.Thumb_Offset)
                else Down.Thumb_Length / 2));
         elsif Across.Visible
           and then Files.Rendering.Hit.Contains
             (X, Y, Across.Track_X, Across.Track_Y, Across.Track_Length, Across.Thickness)
         then
            return Scroll_Drag_Begin_Action
              (Scroll_Preview_Across,
               (if Within (X, Across.Track_X + Across.Thumb_Offset, Across.Thumb_Length)
                then X - (Across.Track_X + Across.Thumb_Offset)
                else Across.Thumb_Length / 2));
         end if;
      end;
      if Snapshot.Quick_Look.Searchable then
         declare
            Field : constant Files.Rendering.Layouts.Field_Text_Region :=
              Files.Rendering.Layouts.Dialogs.Preview_Search_Region (Width, Line_Height);
            Buttons : constant Files.Rendering.Layouts.Dialogs.Pattern_Button_Boxes :=
              Files.Rendering.Layouts.Dialogs.Preview_Pattern_Buttons (Width, Line_Height);
         begin
            if Files.Rendering.Hit.Contains
              (X, Y, Field.Field_X, Files.Rendering.Layouts.Toolbar_Box_Y (QL.Toolbar_Y, Line_Height),
               Field.Field_Width, Guikit.Layout.Toolbar_Input_Height (Line_Height))
            then
               return Text_Click
                 (Files.UI_Types.Focus_Preview_Search,
                  Cursor_At
                    (Text       => Snapshot.Quick_Look.Search_Text,
                     Text_X     => Field.X,
                     Click_X    => X,
                     Text_Width => Field.Width,
                     Focused    => Snapshot.Focus = Files.UI_Types.Focus_Preview_Search));
            end if;
            for Which in Buttons'Range loop
               if Files.Rendering.Hit.Contains
                 (X, Y, Buttons (Which).X, QL.Toolbar_Y + Buttons (Which).Y, Buttons (Which).Width,
                  Buttons (Which).Height)
               then
                  return (Kind => Search_Control_Input_Action, Search_Control => Which);
               end if;
            end loop;
         end;
      end if;
      for Button in Files.Rendering.Layouts.Dialogs.Preview_Button loop
         if Files.Rendering.Layouts.Dialogs.Has_Preview_Button (Snapshot.Quick_Look, Button)
           and then Files.Rendering.Hit.Contains
             (X, Y, QL.Buttons (Button).X, QL.Buttons (Button).Y,
              QL.Buttons (Button).Width, QL.Buttons (Button).Height)
         then
            return Command_Action (Files.Rendering.Layouts.Dialogs.Preview_Button_Commands (Button));
         end if;
      end loop;
      --  An image or a page larger than its box is dragged about in it, one
      --  with text to select while Ctrl is held.
      if Snapshot.Quick_Look.Full_Width > 0
        and then (Modifiers (Guikit.Input.Control_Key) or else not Snapshot.Quick_Look.Searchable)
        and then Files.Rendering.Hit.Contains
          (X, Y, QL.Content_X, QL.Content_Y, QL.Content_Width, QL.Content_Height)
      then
         return Scroll_Drag_Begin_Action (Scroll_Preview_Image, 0);
      elsif Snapshot.Quick_Look.Searchable and then Y >= QL.Body_Y then
         return
           (Kind   => Preview_Text_Input_Action,
            Spot   =>
              Files.Rendering.Layouts.Dialogs.Preview_Spot_At (Snapshot.Quick_Look, QL, Layout, X, Y, Line_Height),
            Unit   => Files.Rendering.Layouts.Dialogs.Preview_Unit_At (Snapshot.Quick_Look, QL, X, Line_Height),
            others => <>);
      end if;
      return No_Action;
   end Quick_Look_Click;

   --  The color-label picker: a swatch click chooses that label, the close
   --  button or a click outside the panel closes it, and a click inside the
   --  body is swallowed.
   function Label_Picker_Click return Input_Action is
      Picker : constant Files.Rendering.Layouts.Dialogs.Label_Picker_Layout :=
        Files.Rendering.Layouts.Dialogs.Calculate_Label_Picker_Layout (Layout, Line_Height);
   begin
      for Index in Picker.Swatches'Range loop
         declare
            Swatch : constant Files.Rendering.Layouts.Dialogs.Label_Swatch_Bounds := Picker.Swatches (Index);
         begin
            if Files.Rendering.Hit.Contains (X, Y, Swatch.X, Swatch.Y, Swatch.Width, Swatch.Height) then
               return Label_Choice_Action (Files.UI_Types.Label_For_Swatch (Index));
            end if;
         end;
      end loop;
      if Close_Button_Hit (Picker.Close_Button)
        or else not Files.Rendering.Hit.Contains (X, Y, Picker.X, Picker.Y, Picker.Width, Picker.Height)
      then
         return Dismiss;
      end if;
      return No_Action;
   end Label_Picker_Click;

   --  The print dialog: a control of it answers, its close button closes it,
   --  and any other click is swallowed -- one beside it too, which would lose
   --  what was chosen.
   function Print_Dialog_Click return Input_Action is
      Place : constant Files.Rendering.Layouts.Dialogs.Print_Dialog_Layout :=
        Files.Rendering.Layouts.Dialogs.Calculate_Print_Dialog_Layout (Layout, Line_Height);
   begin
      return
        (if Close_Button_Hit (Place.Close_Button) then Dismiss
         else (Kind         => Print_Dialog_Click_Input_Action,
               Print_Button => Files.Rendering.Layouts.Dialogs.Print_Button_At (Place, X, Y)));
   end Print_Dialog_Click;

   --  The palette: its close button closes it; any other click inside it
   --  becomes a palette click carrying the coordinates, which
   --  Guikit.Command_Palette hit-tests (a search-box or gap click resolves to
   --  no row). Clicks outside dismiss nothing.
   function Palette_Click return Input_Action is
      Palette_Layout : constant Files.Rendering.Layouts.Command_Palette_Layout :=
        Files.Rendering.Layouts.Calculate_Command_Palette_Layout (Layout, Line_Height);
   begin
      if Close_Button_Hit (Palette_Layout.X, Palette_Layout.Y, Palette_Layout.Width, Palette_Layout.Height) then
         return Dismiss;
      elsif Files.Rendering.Hit.Contains
        (X, Y, Palette_Layout.X, Palette_Layout.Y, Palette_Layout.Width, Palette_Layout.Height)
      then
         return (Kind => Command_Result_Click_Input_Action, Click_X => X, Click_Y => Y);
      end if;
      return No_Action;
   end Palette_Click;

   --  The settings pane: its close button closes it; any other click inside
   --  it becomes a settings click carrying the coordinates, which
   --  Guikit.Settings_Panel hit-tests (focusing, toggling, choosing, stepping
   --  or pressing a button); one outside is swallowed.
   function Settings_Pane_Click return Input_Action is
      Settings_Pane : constant Guikit.Layout.Settings_Pane_Layout :=
        Files.Rendering.Layouts.Settings_Pane_Region (Layout, Line_Height);
   begin
      --  The settings' own window has no close button of the pane's.
      if not Snapshot.Settings_Window
        and then Close_Button_Hit (Settings_Pane.X, Settings_Pane.Y, Settings_Pane.Width, Settings_Pane.Height)
      then
         return Dismiss;
      elsif Files.Rendering.Hit.Contains
        (X, Y, Settings_Pane.X, Settings_Pane.Y, Settings_Pane.Width, Settings_Pane.Height)
      then
         return (Kind => Settings_Click_Input_Action, Click_X => X, Click_Y => Y);
      end if;
      return No_Action;
   end Settings_Pane_Click;

   --  The regexp helper: its close button closes it, any other press in it
   --  is its form's to resolve, and one outside it is swallowed.
   function Regexp_Helper_Click return Input_Action is
      Box : constant Guikit.Layout.Settings_Pane_Layout :=
        Files.Rendering.Layouts.Regexp_Helper_Region (Layout, Line_Height);
   begin
      if Close_Button_Hit (Box.X, Box.Y, Box.Width, Box.Height) then
         return Dismiss;
      end if;
      --  An open list may reach out of the helper.
      return (Kind => Regexp_Click_Input_Action, Click_X => X, Click_Y => Y);
   end Regexp_Helper_Click;

   --  The root selector: its close button closes it, a row opens that root,
   --  the toolbar's drive button toggles it, a click elsewhere inside it is
   --  swallowed, and one outside it closes it.
   function Root_Selector_Click return Input_Action is
      Root_Layout : constant Files.Rendering.Layouts.Root_Selector_Layout :=
        Files.Rendering.Layouts.Calculate_Root_Selector_Layout (Snapshot, Layout, Line_Height);
      Root_Index  : constant Natural :=
        Files.Rendering.Hit.Root_Path_At
          (Files.Rendering.Layouts.Dialogs.Calculate_Root_Path_Layout (Snapshot, Root_Layout), X, Y);
   begin
      if Close_Button_Hit (Root_Layout.Close_Button) then
         return Dismiss;
      elsif Root_Index /= 0 then
         return (Kind => Root_Click_Input_Action, Root_Index => Root_Index);
      elsif Files.Rendering.Hit.Toolbar_Command_At
          (X, Y, Width, Files.Rendering.Layouts.Toolbar_Y (Snapshot, Line_Height), Line_Height)
        = Files.Commands.Select_Drive_Command
      then
         return Command_Action (Files.Commands.Select_Drive_Command);
      elsif Files.Rendering.Hit.Contains
        (X, Y, Root_Layout.X, Root_Layout.Y, Root_Layout.Width, Root_Layout.Height)
      then
         return No_Action;
      end if;
      return Dismiss;
   end Root_Selector_Click;

   --  The search bar's open menu: an option is chosen, a click on its padding
   --  is swallowed, and one outside it, on its box too, closes it.
   function Search_Menu_Click return Input_Action is
      Menu   : constant Files.Rendering.Layouts.Search_Bar.Menu_Place :=
        Files.Rendering.Layouts.Search_Bar.Menu_Place_Of (Snapshot, Layout, Line_Height);
      Option : constant Natural := Files.Rendering.Layouts.Search_Bar.Option_At (Menu, X, Y);
   begin
      if Option > 0 then
         return (Kind => Search_Option_Input_Action, Search_Option => Option);
      elsif Files.Rendering.Hit.Contains (X, Y, Menu.X, Menu.Y, Menu.Width, Menu.Height) then
         return No_Action;
      end if;
      return Dismiss;
   end Search_Menu_Click;

   --  The context menu: a row runs its command, a click on its padding or a
   --  separator is swallowed, and one outside it closes it.
   function Context_Menu_Click return Input_Action is
      Menu : constant Files.Rendering.Layouts.Menus.Context_Menu_Layout :=
        Files.Rendering.Layouts.Menus.Calculate_Context_Menu_Layout (Snapshot, Width, Height, Line_Height);
      Row  : constant Natural := Files.Rendering.Hit.Context_Menu_Row_At (Menu, X, Y);
   begin
      if Row in 1 .. Menu.Row_Count then
         return (Kind => Context_Menu_Command_Input_Action, Menu_Command => Menu.Rows (Row).Command);
      elsif Files.Rendering.Hit.Context_Menu_Contains (Menu, X, Y) then
         return No_Action;
      end if;
      return Dismiss;
   end Context_Menu_Click;
begin
   Handled := Position /= 0;
   Result := No_Action;
   if not Handled then
      return;
   end if;
   case Files.UI_Types.Overlay_Stack (Position) is
      when Files.UI_Types.Foreground_Job_Overlay  => Result := Progress_Click;
      when Files.UI_Types.Paste_Conflict_Overlay  => Result := Conflict_Click;
      when Files.UI_Types.Command_Palette_Overlay => Result := Palette_Click;
      when Files.UI_Types.Settings_Pane_Overlay   => Result := Settings_Pane_Click;
      when Files.UI_Types.Regexp_Helper_Overlay   => Result := Regexp_Helper_Click;
      when Files.UI_Types.Root_Selector_Overlay   => Result := Root_Selector_Click;
      when Files.UI_Types.Label_Picker_Overlay    => Result := Label_Picker_Click;
      when Files.UI_Types.Quick_Look_Overlay      => Result := Quick_Look_Click;
      when Files.UI_Types.Print_Dialog_Overlay    => Result := Print_Dialog_Click;
      when Files.UI_Types.Context_Menu_Overlay    => Result := Context_Menu_Click;
      when Files.UI_Types.Search_Menu_Overlay     => Result := Search_Menu_Click;
      when Files.UI_Types.Sort_Menu_Overlay
         | Files.UI_Types.Tree_Pick_Overlay       =>
         Handled := False;
   end case;
end Overlay_Click;

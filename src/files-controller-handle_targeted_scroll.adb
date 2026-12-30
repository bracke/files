with Files.Model.Info_Pane;
separate (Files.Controller)
   function Handle_Targeted_Scroll
     (Model  : in out Files.Model.Window_Model;
      Target : Files.Input_Actions.Scroll_Target;
      Lines  : Integer)
      return Controller_Result
   is
      Top     : Files.Model.Input_Overlay;
      Has_Top : constant Boolean := Files.Model.Topmost_Overlay (Model, Top);
   begin
      if Lines = 0 then
         return Make_Result (Controller_Ignored);
      end if;

      --  The overlay on top takes the wheel (Files.UI_Types.Overlay_Stack): a
      --  target that is not its own region is contained, as it contains
      --  clicks and character input (Files.Input_Actions.Overlay_Scroll_Target).
      if Has_Top and then Target /= Files.Input_Actions.Overlay_Scroll_Target (Top) then
         return Make_Result (Controller_Ignored);
      end if;

      case Target is
         --  Not over any scrollable region: nothing moves. A full-size
         --  preview's bars are only dragged (Scroll_To), never stepped.
         when Files.Input_Actions.No_Scroll_Target
            | Files.Input_Actions.Scroll_Preview_Down
            | Files.Input_Actions.Scroll_Preview_Across
            | Files.Input_Actions.Scroll_Preview_Image =>
            null;
         when Files.Input_Actions.Scroll_Command_Palette =>
            if Files.Model.Command_Palette.Is_Open (Model) then
               Files.Overlays.Command_Palette.Ensure_Listed (Model);
               if Files.Model.Command_Palette.Result_Count (Model) = 0 then
                  return Make_Result (Controller_Ignored);
               else
                  Scroll_Palette_Selection (Model, Lines);
                  return Make_Result (Controller_Palette_Updated);
               end if;
            end if;
         when Files.Input_Actions.Scroll_Root_Selector =>
            if Files.Model.Root_Selector.Is_Open (Model) then
               declare
                  Old_Index : constant Natural := Files.Model.Root_Selector.Selected_Index (Model);
                  Count     : constant Natural := Files.Model.Root_Selector.Count (Model);
                  Wanted    : constant Integer :=
                    (if Lines > 0 then Integer'Min (Count, Old_Index + Integer'Min (Lines, Count))
                     else Integer'Max (1, Old_Index - Integer'Min (Count, (if Lines = Integer'First then Count
                                                                           else -Lines))));
               begin
                  if Count > 0 and then Wanted /= Old_Index then
                     Files.Model.Root_Selector.Set_Selected_Index (Model, Wanted);
                     return Make_Result (Controller_Selection_Moved);
                  end if;
               end;
            end if;
         when Files.Input_Actions.Scroll_Quick_Look =>
            if Files.Model.Quick_Look.Is_Open (Model) then
               return Scroll_Result (Model, Target, Lines);
            end if;
         when Files.Input_Actions.Scroll_Info_Pane =>
            if Files.Model.Info_Pane.Info_Pane_Is_Open (Model) then
               return Scroll_Result (Model, Target, Lines);
            end if;
         when Files.Input_Actions.Scroll_Tree_Panel =>
            if Files.Model.Tree_Panel.Is_Open (Model) then
               return Scroll_Result (Model, Target, Lines);
            end if;
         when Files.Input_Actions.Scroll_Settings_Pane =>
            if Files.Model.Settings_Pane.Is_Open (Model) then
               return Scroll_Result (Model, Target, Lines);
            end if;
         when Files.Input_Actions.Scroll_Regexp_Helper =>
            if Files.Model.Regexp_Helper.Is_Open (Model) then
               Files.Model.Regexp_Helper.Scroll (Model, Lines);
               return Make_Result (Controller_Text_Updated);
            end if;
         when Files.Input_Actions.Scroll_Main_View =>
            return Scroll_Result (Model, Target, Lines);
      end case;

      return Make_Result (Controller_Ignored);
   end Handle_Targeted_Scroll;

separate (Files.Commands.Status.Status_Of)
   function Overlay_Status (Command : Overlay_Command) return Command_Status is
   begin
      case Command is
         when Close_Overlay_Command =>
            --  Nothing open to close: Escape just does nothing.
            return Require (Files.Model.Has_Something_To_Close (Model));
         when Open_Selected_Root_Command =>
            return Require (Valid_Root_Selected, Root_Unselected_Reason);
         when Eject_Selected_Root_Command =>
            return
              All_Of
                (Require (Valid_Root_Selected, Root_Unselected_Reason),
                 Require
                   (Valid_Root_Selected
                    and then Files.Model.Root_Selector.Is_Removable
                      (Model, Files.Model.Root_Selector.Selected_Index (Model)),
                    Eject_Unavailable_Reason));
         when Clear_Filter_Command =>
            return Require (Files.Model.Filtering.Can_Clear (Model), Filter_Empty_Reason);
         when Stop_Search_Command =>
            --  No search going on: nothing to stop.
            return Require (Files.Model.Filtering.Search_Is_Running (Model));
         when Search_Recursive_Command | Search_Contents_Command =>
            return
              All_Of
                (Require (not Files.Model.Filtering.Asks_Nothing (Model), Filter_Empty_Reason),
                 Not_Recent_View, Has_Directory);
         when Find_Duplicates_Command | Find_Empty_Folders_Command | Find_Broken_Links_Command =>
            return All_Of (Ordinary_View, Has_Directory);
         when Save_Search_Command =>
            return
              All_Of
                (Require (not Files.Model.Filtering.Asks_Nothing (Model), Filter_Empty_Reason),
                 Require (not Files.Model.Filtering.Has_Bad_Pattern (Model)),
                 Ordinary_View, Has_Directory);
         when Open_Saved_Search_Command | Rename_Saved_Search_Command | Remove_Saved_Search_Command =>
            --  The one the folder tree's highlight is on.
            return Require (Files.Model.Tree_Panel.Highlighted_Search (Model) /= "");
         when Forget_Own_Command =>
            --  The prompt itself says when there are none.
            return Require (True);
         when Save_Settings_Command
            | Reset_Settings_Command =>
            return Require (Files.Model.Settings_Pane.Is_Open (Model), Settings_Closed_Reason);
      end case;
   end Overlay_Status;

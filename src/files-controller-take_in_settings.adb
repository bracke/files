separate (Files.Controller)
   procedure Take_In_Settings
     (Model          : in out Files.Model.Window_Model;
      Before         : Files.Settings.Settings_Model;
      Settings       : Files.Settings.Settings_Model;
      Follow_Listing : Boolean := True)
   is
      use type Files.Types.Sort_Field;
   begin
      Refresh_Open_Pane (Model, Before, Settings);
      --  Shortcuts are the process's, rebound in the other window; this
      --  window's palette listed them before.
      if Files.Model.Command_Palette.Is_Open (Model) then
         Files.Model.Command_Palette.Relist (Model);
      end if;
      Follow_Favorites (Model, Before, Settings);
      --  The sort is shared like the hidden filter: every window shows the
      --  order the settings hold, so a later command here never writes an
      --  order back that another window has since replaced. A sort alone
      --  needs no read, folder or search results alike.
      if Before.Sort_Field_Value /= Settings.Sort_Field_Value
        or else Before.Sort_Ascending /= Settings.Sort_Ascending
      then
         Files.Model.Apply_Sort (Model, Settings.Sort_Field_Value, Settings.Sort_Ascending);
      end if;
      if Follow_Listing then
         declare
            Reloaded : constant Files.Operation_Results.Operation_Result :=
              Follow_Listing_Settings (Model, Before, Settings);
            pragma Unreferenced (Reloaded);
         begin
            null;
         end;
      end if;
   end Take_In_Settings;

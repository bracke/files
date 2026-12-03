separate (Files.Controller)
   procedure Refresh_Open_Pane
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : Files.Settings.Settings_Model) is
   begin
      if Files.Model.Settings_Pane.Is_Open (Model) then
         declare
            use type Files.Settings.Settings_Draft;
            Shown     : constant Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Model);
            Refreshed : constant Files.Settings.Settings_Draft :=
              Files.Overlays.Settings_Form.Refresh_Draft (Shown, Before, Settings);
         begin
            if Refreshed /= Shown then
               Files.Overlays.Settings_Form.Set_Draft (Model, Refreshed);
            end if;
            --  A command that changed them saved Settings (another window's
            --  save is adopted the same way): the pane's next change is
            --  weighed against them.
            if not Files.Settings.Same_Content (Before, Settings) then
               Files.Overlays.Settings_Form.Mark_Saved (Model, Settings);
            end if;
         end;
      end if;
   end Refresh_Open_Pane;

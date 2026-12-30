separate (Files.Controller)
   function Follow_Listing_Settings
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result
   is
      use type Files.Settings.String_Maps.Map;
   begin
      if Before.Show_Hidden_Files = Settings.Show_Hidden_Files
        and then Before.Extension_Filetypes = Settings.Extension_Filetypes
        and then Before.Icon_Mappings = Settings.Icon_Mappings
      then
         return Empty_Operation;
      elsif Files.Model.Filtering.Search_Results_Are_Active (Model)
        and then Settings.Show_Hidden_Files
        and then not Before.Show_Hidden_Files
      then
         --  The search may have left hidden items out and not looked inside
         --  hidden folders: only searching again can show what they hold.
         --  The results stop hiding what they hold meanwhile.
         Files.Model.Reapply_Listing_Settings (Model, Settings, Reclassify => False);
         if Files.Model.Filtering.Search_Is_Running (Model)
           and then Files.Model.Filtering.Query (Model) = Files.Model.Filtering.Search_Query (Model)
           and then Files.Model.Filtering.Search_Scope_Of (Model) in Files.UI_Types.Tree_Search_Scope
         then
            --  Still going on: it starts over, looking at them too.
            return Files.Refresh.Start_Search (Model, Settings, Files.Model.Filtering.Search_Scope_Of (Model));
         end if;
         return Files.Operations.Reload_View (Model, Settings);
      elsif Files.Model.Filtering.Search_Results_Are_Active (Model) then
         Files.Model.Reapply_Listing_Settings
           (Model, Settings,
            Reclassify => Before.Extension_Filetypes /= Settings.Extension_Filetypes
                          or else Before.Icon_Mappings /= Settings.Icon_Mappings);
         return Empty_Operation;
      else
         return Files.Operations.Refresh (Model, Settings, Measure_Again => False);
      end if;
   end Follow_Listing_Settings;

separate (Files.Controller)
   procedure Follow_Favorites
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : Files.Settings.Settings_Model)
   is
      use type Files.Settings.Saved_Search_Vectors.Vector;
   begin
      --  Seeding reads the volumes: only for a changed list.
      if Files.Model.Tree_Panel.Is_Seeded (Model)
        and then
          (Settings.Searches /= Before.Searches
           or else not Files.Settings.Path_References.Same_Favorites
                         (Settings, Files.Settings.Path_References.Favorite_Paths (Before)))
      then
         Files.Operations.Tree.Seed_Tree (Model, Settings);
      end if;
   end Follow_Favorites;

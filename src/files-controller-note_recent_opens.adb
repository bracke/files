separate (Files.Controller)
   procedure Note_Recent_Opens
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean)
   is
      Taken   : constant Files.Types.Path_Move_Vectors.Vector := Files.Model.Recent.Take_Path_Moves (Model);
      Moved   : Files.Settings.Settings_Model := Settings;
      Moves   : constant Boolean := With_Moves (Moved, Taken);
      Opened  : constant Files.Types.String_Vectors.Vector := Files.Model.Recent.Take_Recent_Opens (Model);
      Updated : Files.Settings.Settings_Model := Moved;
   begin
      Accepted := False;
      for Path of Opened loop
         Files.Settings.Path_References.Note_Recent (Updated, To_String (Path));
      end loop;
      if not Moves and then Opened.Is_Empty then
         return;
      end if;
      --  One edit, one write. Should the longer recent list make the file
      --  too big to load again, the moves still go in on their own: a
      --  refused recent list must not keep labels on paths that are gone.
      --  Should the moves themselves not fit, the paths they left are
      --  forgotten instead.
      Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
      if not Accepted and then Moves and then not Opened.Is_Empty then
         Commit_Settings (Model, Settings, Moved, Settings_Path, Accepted => Accepted);
      end if;
      if not Accepted and then Moves then
         Forget_Refused_Moves (Model, Settings, Settings_Path, Taken);
      end if;
   end Note_Recent_Opens;

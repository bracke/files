separate (Files.Controller)
   procedure End_Window
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Width         : Natural;
      Height        : Natural;
      Dragged       : Boolean := False)
   is
      Held    : Boolean;
      Sized   : constant Boolean :=
        Width > 0 and then Height > 0
        and then (Settings.Window_Width /= Width or else Settings.Window_Height /= Height);
      Saved   : Commit_Outcome;
      Updated : Files.Settings.Settings_Model :=
        (if Sized then (Settings with delta Window_Width => Width, Window_Height => Height) else Settings);
      Moved   : Boolean;
   begin
      Finish_Stopped_Operation (Model, Settings);
      Release_Jobs (Model);
      Files.Operations.History.Release_History (Model);
      --  A drag cut short is owed its write as a held step is.
      Held := Files.Model.Take_Held_Save (Model) or else Dragged;
      --  What the jobs moved, renamed or removed before they stopped -- a
      --  paste's items so far, an operation helper's -- is followed in the
      --  same write: no later step of this window would follow it.
      declare
         Moves : constant Files.Types.Path_Move_Vectors.Vector := Files.Model.Recent.Take_Path_Moves (Model);
      begin
         Moved := With_Moves (Updated, Moves);
         --  One write, following nothing: the size and the moves (with what
         --  a held key or a drag put in force), or the held settings alone
         --  when nothing else changed or the write was refused.
         if Sized or else Moved then
            Saved := Commit (Model, Settings, Updated, Settings_Path, Own => Follow_None, Taken_In => Follow_None);
            if not Saved.Accepted and then Moved then
               Forget_Refused_Moves
                 (Model, Settings, Settings_Path, Moves, Own => Follow_None, Taken_In => Follow_None);
            end if;
         end if;
      end;
      if Held and then not Saved.Accepted then
         Saved.Saved := Persisted (Model, Settings, Settings_Path, Taken_In => Follow_None);
      end if;
   end End_Window;

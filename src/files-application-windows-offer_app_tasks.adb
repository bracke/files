with Hostkit.App_Tasks;

with Files.Application.Homepage;
with Files.Application.Place_History;
with Files.Localization;
with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;
with Files.Model.Tabs;
with Files.Settings.Path_References;
with Files.Settings.Saved_Searches;

--  The program's icon offers New Window, Files' page on the web, the ten folders used last
--  (Files.Settings.Path_References.Recent_Folders) and the first ten saved
--  searches, offered again whenever the recent list or the searches' names
--  change: they are compared once a pass, the disk read only when one
--  changed. A place or search chosen starts files on it (on macOS, a window
--  here: Host_Tabs). On Linux the places go into a copy of files.desktop
--  in the user's applications folder (Hostkit.App_Tasks), but for KDE, which
--  keeps the folders shown itself (Files.Application.Place_History): each
--  is told to it as it comes first in the list, and all are forgotten there
--  as the list is cleared. A window that keeps no
--  settings (a smoke scenario's) offers nothing.
separate (Files.Application.Windows)
procedure Offer_App_Tasks
  (Runtime_Windows : Runtime_Window_Vectors.Vector; State : in out Event_Loop_State) is
   Places_Offered   : constant := 10;
   Searches_Offered : constant := 10;
begin
   for Runtime of Runtime_Windows loop
      if Runtime.Handle /= null
        and then Length (Runtime.Settings_Path) > 0
        and then not Files.Model.Settings_Pane.Is_Window (Runtime.Model)
        and then not Files.Model.Quick_Look.Is_Window (Runtime.Model)
      then
         declare
            Recent : constant Files.Types.String_Vectors.Vector :=
              Files.Settings.Path_References.Recent_Paths (Runtime.Settings);
            Names      : constant Files.Types.String_Vectors.Vector :=
              Files.Settings.Saved_Searches.Names (Runtime.Settings);
            Outcome    : Hostkit.App_Tasks.Publication;
            Searches   : Hostkit.App_Tasks.Task_Vectors.Vector;
            Tasks      : Hostkit.App_Tasks.Task_Vectors.Vector;
            Places     : Hostkit.App_Tasks.Task_Vectors.Vector;
            New_Window : Hostkit.App_Tasks.App_Task;
            Homepage   : Hostkit.App_Tasks.App_Task;
            Kept       : constant Boolean := Files.Application.Place_History.Is_Kept;
         begin
            if State.App_Tasks_Offered and then Files.Types.String_Vectors."=" (Recent, State.Offered_Recent)
              and then Files.Types.String_Vectors."=" (Names, State.Offered_Searches)
            then
               return;
            end if;
            if Kept and then State.App_Tasks_Offered then
               if Recent.Is_Empty then
                  --  Clear Recent: the desktop's record of it goes too.
                  Files.Application.Place_History.Forget;
                  State.Noted_Place := Null_Unbounded_String;
               end if;
               for Folder of Files.Settings.Path_References.Recent_Folders (Runtime.Settings, 1) loop
                  if Folder /= State.Noted_Place then
                     Files.Application.Place_History.Note (To_String (Folder));
                     State.Noted_Place := Folder;
                  end if;
               end loop;
            end if;
            State.Offered_Recent := Recent;
            State.Offered_Searches := Names;
            State.App_Tasks_Offered := True;
            New_Window.Title := To_Unbounded_String (Files.Localization.Text ("command.window.new"));
            New_Window.Arguments.Append (To_Unbounded_String ("--new-window"));
            Tasks.Append (New_Window);
            Homepage.Title := To_Unbounded_String (Files.Localization.Text ("app_task.homepage"));
            Homepage.Arguments.Append (To_Unbounded_String (Files.Application.Homepage.Option));
            Tasks.Append (Homepage);
            for Folder of Files.Settings.Path_References.Recent_Folders
              (Runtime.Settings, (if Kept then 0 else Places_Offered))
            loop
               declare
                  Place : Hostkit.App_Tasks.App_Task;
               begin
                  Place.Title := To_Unbounded_String (Files.Model.Tabs.Name_For (To_String (Folder)));
                  Place.Description := Folder;
                  Place.Arguments.Append (Folder);
                  Places.Append (Place);
               end;
            end loop;
            for Name of Names loop
               exit when Natural (Searches.Length) = Searches_Offered;
               Searches.Append
                 (Hostkit.App_Tasks.App_Task'
                    (Title       => Name,
                     Arguments   =>
                       Hostkit.String_Vectors.To_Vector
                         (To_Unbounded_String (Files.Application.Search_Option) & Name, 1),
                     Description => Null_Unbounded_String,
                     Icon        => To_Unbounded_String ("edit-find")));
            end loop;
            Hostkit.App_Tasks.Publish
              (Result       => Outcome,
               Tasks        => Tasks,
               Recent_Title => Files.Localization.Text ("command.navigate.recent"),
               Recent       => Places,
               Other_Title  => Files.Localization.Text ("app_task.searches"),
               Other        => Searches,
               Desktop_Id   => "files.desktop");
         end;
         return;
      end if;
   end loop;
end Offer_App_Tasks;

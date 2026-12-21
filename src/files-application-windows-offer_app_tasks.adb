with Hostkit.App_Tasks;

with Files.Localization;
with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;
with Files.Model.Tabs;
with Files.Settings.Path_References;

--  The program's icon offers New Window and the ten folders used last
--  (Files.Settings.Path_References.Recent_Folders), offered again whenever
--  the recent list changes: it is compared once a pass, the disk read only
--  when it changed. A place chosen starts files on it (on macOS, a window
--  here: Host_Tabs). On Linux the places go into a copy of files.desktop
--  in the user's applications folder (Hostkit.App_Tasks).
separate (Files.Application.Windows)
procedure Offer_App_Tasks
  (Runtime_Windows : Runtime_Window_Vectors.Vector; State : in out Event_Loop_State) is
   Places_Offered : constant := 10;
begin
   for Runtime of Runtime_Windows loop
      if Runtime.Handle /= null
        and then not Files.Model.Settings_Pane.Is_Window (Runtime.Model)
        and then not Files.Model.Quick_Look.Is_Window (Runtime.Model)
      then
         declare
            Recent : constant Files.Types.String_Vectors.Vector :=
              Files.Settings.Path_References.Recent_Paths (Runtime.Settings);
            Tasks      : Hostkit.App_Tasks.Task_Vectors.Vector;
            Places     : Hostkit.App_Tasks.Task_Vectors.Vector;
            New_Window : Hostkit.App_Tasks.App_Task;
         begin
            if State.App_Tasks_Offered and then Files.Types.String_Vectors."=" (Recent, State.Offered_Recent) then
               return;
            end if;
            State.Offered_Recent := Recent;
            State.App_Tasks_Offered := True;
            New_Window.Title := To_Unbounded_String (Files.Localization.Text ("command.window.new"));
            New_Window.Arguments.Append (To_Unbounded_String ("--new-window"));
            Tasks.Append (New_Window);
            for Folder of Files.Settings.Path_References.Recent_Folders (Runtime.Settings, Places_Offered) loop
               declare
                  Place : Hostkit.App_Tasks.App_Task;
               begin
                  Place.Title := To_Unbounded_String (Files.Model.Tabs.Name_For (To_String (Folder)));
                  Place.Description := Folder;
                  Place.Arguments.Append (Folder);
                  Places.Append (Place);
               end;
            end loop;
            Hostkit.App_Tasks.Set
              (Tasks, Files.Localization.Text ("command.navigate.recent"), Places, Desktop_Id => "files.desktop");
         end;
         return;
      end if;
   end loop;
end Offer_App_Tasks;

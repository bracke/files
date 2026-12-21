with Files.Session;
with Files.Model.Quick_Look;
separate (Files.Application.Windows)
procedure Release_Window (Runtime : in out Runtime_Window) is
begin
   --  An opened window ends through the controller: its jobs released
   --  (helpers stopped before a settings write or graphics shutdown can
   --  delay native cleanup), its history (originals kept for Undo go to the
   --  system trash), then one settings write following nothing -- what a
   --  held key deferred or a column drag the close cut short put in force,
   --  with its size kept for the next window. One never
   --  opened has only jobs to release. Either way the watch goes.
   --  A browser window's tabs are kept for the next start (Files.Session):
   --  the last window closed is the one files opens again.
   if Runtime.Handle /= null
     and then not Files.Model.Settings_Pane.Is_Window (Runtime.Model)
     and then not Files.Model.Quick_Look.Is_Window (Runtime.Model)
   then
      declare
         Saved : Files.Session.Saved_Tabs;
      begin
         if Runtime.Tabs.Is_Empty then
            Saved.Paths.Append (To_Unbounded_String (Files.Model.Current_Path (Runtime.Model)));
         else
            for Index in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index loop
               Saved.Paths.Append
                 (To_Unbounded_String
                    (Files.Model.Current_Path
                       (if Index = Runtime.Active_Tab then Runtime.Model else Runtime.Tabs (Index))));
            end loop;
            Saved.Active := Runtime.Active_Tab;
         end if;
         Files.Session.Save (To_String (Runtime.Settings_Path), Saved);
      end;
   end if;
   --  The hidden tabs end as a window does, without its size.
   for Index in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index loop
      if Index /= Runtime.Active_Tab then
         Files.Controller.End_Window
           (Runtime.Tabs (Index), Runtime.Settings, To_String (Runtime.Settings_Path), Width => 0, Height => 0);
      end if;
   end loop;
   Runtime.Tabs.Clear;
   Runtime.Tab_Settings.Clear;
   if Runtime.Handle /= null then
      declare
         Window_W : Glfw.Size := 0;
         Window_H : Glfw.Size := 0;
      begin
         --  The settings' own window keeps its size to itself: what is
         --  saved is a browser window's.
         if Glfw.Windows.Initialized (As_Window (Runtime.Handle))
           and then not Files.Model.Settings_Pane.Is_Window (Runtime.Model)
           and then not Files.Model.Quick_Look.Is_Window (Runtime.Model)
         then
            Glfw.Windows.Get_Size (As_Window (Runtime.Handle), Window_W, Window_H);
         end if;
         --  A window closing has no error line left to read a failure on.
         Files.Controller.End_Window
           (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path),
            Width  => (if Window_W > 0 and then Window_H > 0 then Natural (Window_W) else 0),
            Height => (if Window_W > 0 and then Window_H > 0 then Natural (Window_H) else 0),
            Dragged => Runtime.Column_Resize.Active and then Runtime.Column_Resize.Changed);
         Runtime.Column_Resize.Active := False;
         Runtime.Column_Resize.Changed := False;
      end;
   else
      Files.Controller.Release_Jobs (Runtime.Model);
   end if;
   Files.Refresh.Watch.Release_Watch (Runtime.Watch);
   --  The background readers' slots for this window go with it.
   Files.Application.Extra_Info_Reader.Release (Runtime.Key);
   Files.Application.Preview_Decoder.Release (Runtime.Key);
   Files.Application.Tree_Reader.Release (Runtime.Key);
   if Runtime.Handle = null then
      return;
   end if;
   Guikit.Vulkan.Shutdown (Runtime.Vulkan);
   if Glfw.Windows.Initialized (As_Window (Runtime.Handle)) then
      Glfw.Windows.Drop.Paths.Forget (As_Window (Runtime.Handle));
      Glfw.Windows.Destroy (As_Window (Runtime.Handle));
   end if;
   Free_Window (Runtime.Handle);
   Guikit.Accessibility.Session.Forget (Guikit.Accessibility.Window_Id (Runtime.Key));
end Release_Window;

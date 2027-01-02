with Files.Application.Trash_Ageing;
with Files.Application.Checksum_Reader;
with Files.Application.Handover_Runner;
with Files.Application.Server_Connector;
with Files.Extracting;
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
   --  The hidden tabs end as a window does, without its size.
   for Index in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index loop
      if Index /= Runtime.Active_Tab then
         Files.Controller.End_Window
           (Runtime.Tabs (Index), Runtime.Settings, To_String (Runtime.Settings_Path), Width => 0, Height => 0);
      end if;
   end loop;
   --  So does the pane not in use of a split window.
   Panes.End_Other (Runtime);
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
   if Length (Runtime.Text_Work) > 0 then
      Files.Extracting.Discard (To_String (Runtime.Text_Work));
      Runtime.Text_Work := Null_Unbounded_String;
   end if;
   --  The background readers' slots for this window go with it.
   Files.Application.Extra_Info_Reader.Release (Runtime.Key);
   Files.Application.Checksum_Reader.Release (Runtime.Key);
   Files.Application.Server_Connector.Release (Runtime.Key);
   Files.Application.Handover_Runner.Release (Runtime.Key);
   Files.Application.Trash_Ageing.Release (Runtime.Key);
   Files.Application.Preview_Decoder.Release (Runtime.Key);
   Files.Application.Document_Reader.Release (Runtime.Key);
   Files.Application.Copy_Measurer.Release (Runtime.Key);
   Files.Application.Line_Counter.Release (Runtime.Key);
   Files.Application.Print_Runner.Release (Runtime.Key);
   Files.Application.Sound_Player.Release (Runtime.Key);
   Files.Application.Film_Pictures.Release (Runtime.Key);
   Files.Application.Sound_Reader.Release (Runtime.Key);
   Files.Application.Archive_Reader.Release (Runtime.Key);
   Files.Application.Folder_Reader.Release (Runtime.Key);
   Files.Application.Media_Reader.Release (Runtime.Key);
   Files.Application.Text_Reader.Release (Runtime.Key);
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

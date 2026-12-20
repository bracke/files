with Glfw.Windows.Focusing;

with Files.Localization;
with Files.Model.Settings_Pane;

--  The settings in a window of their own. A browser window that opened the
--  settings pane has it closed again and the settings' window opened in its
--  place (or brought to the front when it is open already); that window is
--  the pane and nothing else, shares its changes with the others as any
--  window does (Share_Settings_From), and closes when its pane is closed or
--  when the last browser window is.
separate (Files.Application.Windows)
procedure Host_Settings_Window
  (Runtime_Windows : in out Runtime_Window_Vectors.Vector; State : Event_Loop_State)
is
   --  The settings' window's size before the display's scale.
   Width  : constant := 760;
   Height : constant := 680;

   Asked   : Natural := 0;
   Hosted  : Natural := 0;
   Browser : Boolean := False;
begin
   if not State.Settings_In_Window then
      return;
   end if;
   for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
      if Is_Live (Runtime_Windows (Index)) then
         if Files.Model.Settings_Pane.Is_Window (Runtime_Windows (Index).Model) then
            Hosted := Index;
         else
            Browser := True;
            if Files.Model.Settings_Pane.Is_Open (Runtime_Windows (Index).Model) then
               Asked := Index;
            end if;
         end if;
      end if;
   end loop;

   if Hosted > 0
     and then (not Browser or else not Files.Model.Settings_Pane.Is_Open (Runtime_Windows (Hosted).Model))
   then
      Glfw.Windows.Set_Should_Close (As_Window (Runtime_Windows (Hosted).Handle), True);
      Hosted := 0;
   end if;

   if Asked = 0 then
      return;
   end if;
   Files.Controller.Yield_Settings_Pane (Runtime_Windows (Asked).Model);
   if Hosted > 0 then
      Glfw.Windows.Focusing.Request (As_Window (Runtime_Windows (Hosted).Handle));
      return;
   end if;
   declare
      Settings : constant Files.Settings.Settings_Model := Runtime_Windows (Asked).Settings;
      Path     : constant String := Files.Model.Current_Path (Runtime_Windows (Asked).Model);
      Scale    : constant Float := Float'Max (1.0, Runtime_Windows (Asked).Content_Scale);
      --  Copies: a reference into the windows held across the append
      --  would tamper with them.
      Stored   : constant Unbounded_String := Runtime_Windows (Asked).Settings_Path;
      Window   : Files.Application.Startup_Window;
   begin
      Files.Controller.Open_Settings_Window (Window.Model, Settings, Path);
      Window.Path := To_Unbounded_String (Path);
      Window.Title := To_Unbounded_String (Files.Localization.Text ("settings.title"));
      Append_Runtime_Window
        (Runtime_Windows => Runtime_Windows,
         Startup_Window  => Window,
         Settings        => Settings,
         Settings_Path   => Stored,
         Width           => Natural (Float (Width) * Scale),
         Height          => Natural (Float (Height) * Scale));
   end;
end Host_Settings_Window;

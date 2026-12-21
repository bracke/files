with Glfw.Windows.Focusing;

with Files.Localization;
with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;

--  The settings and the preview in windows of their own. A browser window
--  that opened the settings pane or a preview has it closed again and the
--  window for it opened in its place (or, when one is open already, given
--  the new preview and brought to the front). Such a window is the pane or
--  panel and nothing else, shares the settings with the others as any
--  window does (Share_Settings_From), and closes when its pane or preview
--  is closed or when the last browser window is. A folder opened from a
--  preview makes its window a browser window showing that folder.
separate (Files.Application.Windows)
procedure Host_Settings_Window
  (Runtime_Windows : in out Runtime_Window_Vectors.Vector; State : Event_Loop_State)
is
   type Own_Kind is (Settings_Kind, Preview_Kind);

   --  The windows' sizes before the display's scale.
   Widths  : constant array (Own_Kind) of Natural := [Settings_Kind => 760, Preview_Kind => 900];
   Heights : constant array (Own_Kind) of Natural := [Settings_Kind => 680, Preview_Kind => 720];

   function Is_Own (Model : Files.Model.Window_Model; Kind : Own_Kind) return Boolean is
     (case Kind is
         when Settings_Kind => Files.Model.Settings_Pane.Is_Window (Model),
         when Preview_Kind  => Files.Model.Quick_Look.Is_Window (Model));

   function Shows (Model : Files.Model.Window_Model; Kind : Own_Kind) return Boolean is
     (case Kind is
         when Settings_Kind => Files.Model.Settings_Pane.Is_Open (Model),
         when Preview_Kind  => Files.Model.Quick_Look.Is_Open (Model));

   function Is_Browser (Model : Files.Model.Window_Model) return Boolean is
     (not Is_Own (Model, Settings_Kind) and then not Is_Own (Model, Preview_Kind));

   --  New windows and tabs, as browser windows' commands asked.
   procedure Host_Tabs (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is separate;

   procedure Host (Kind : Own_Kind) is
      Asked   : Natural := 0;
      Hosted  : Natural := 0;
      Browser : Boolean := False;
   begin
      for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
         if Is_Live (Runtime_Windows (Index)) then
            if Is_Own (Runtime_Windows (Index).Model, Kind) then
               Hosted := Index;
            elsif Is_Browser (Runtime_Windows (Index).Model) then
               Browser := True;
               if Shows (Runtime_Windows (Index).Model, Kind) then
                  Asked := Index;
               end if;
            end if;
         end if;
      end loop;

      if Hosted > 0 and then (not Browser or else not Shows (Runtime_Windows (Hosted).Model, Kind)) then
         if Kind = Settings_Kind
           or else Files.Controller.End_Preview_Window (Runtime_Windows (Hosted).Model)
         then
            Glfw.Windows.Set_Should_Close (As_Window (Runtime_Windows (Hosted).Handle), True);
         end if;
         Hosted := 0;
      end if;

      if Asked = 0 then
         return;
      end if;
      if Hosted > 0 then
         case Kind is
            when Settings_Kind =>
               Files.Controller.Yield_Settings_Pane (Runtime_Windows (Asked).Model);
            when Preview_Kind =>
               Files.Controller.Open_Preview_Window
                 (Source   => Runtime_Windows (Asked).Model,
                  Target   => Runtime_Windows (Hosted).Model,
                  Settings => Runtime_Windows (Hosted).Settings);
         end case;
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
         case Kind is
            when Settings_Kind =>
               Files.Controller.Yield_Settings_Pane (Runtime_Windows (Asked).Model);
               Files.Controller.Open_Settings_Window (Window.Model, Settings, Path);
               Window.Title := To_Unbounded_String (Files.Localization.Text ("settings.title"));
            when Preview_Kind =>
               Window.Title := To_Unbounded_String (Files.Model.Quick_Look.Path (Runtime_Windows (Asked).Model));
               Files.Controller.Open_Preview_Window (Runtime_Windows (Asked).Model, Window.Model, Settings);
         end case;
         Window.Path := To_Unbounded_String (Path);
         Append_Runtime_Window
           (Runtime_Windows => Runtime_Windows,
            Startup_Window  => Window,
            Settings        => Settings,
            Settings_Path   => Stored,
            Width           => Natural (Float (Widths (Kind)) * Scale),
            Height          => Natural (Float (Heights (Kind)) * Scale));
      end;
   end Host;
begin
   Host_Tabs (Runtime_Windows);
   if State.Settings_In_Window then
      Host (Settings_Kind);
      Host (Preview_Kind);
   end if;
end Host_Settings_Window;

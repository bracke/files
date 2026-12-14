with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  After the session's Stop, a window that still draws or closes does not
   --  register the application with the screen reader again.
   procedure Test_A11y_Stop_Is_Final (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Session renames Guikit.Accessibility.Session;
      use type Guikit.Accessibility.Window_Id;
      Frame  : constant Frame_Commands := Build_Frame_Commands
        (Sample_Snapshot (2, Files.Preference_Types.Small_Icons), Width => 800, Height => 600, Line_Height => 20);
      Window : constant Guikit.Accessibility.Window_Id :=
        Guikit.Accessibility.Window_Id (Files.Application.New_Window_Key);
      Other  : constant Guikit.Accessibility.Window_Id :=
        Guikit.Accessibility.Window_Id (Files.Application.New_Window_Key);
      Before : Natural;
   begin
      --  Two windows published before Stop: each first tree goes to the
      --  host, so the count below would see one after it.
      Session.Start;
      Before := Session.Host_Publishes;
      Session.Publish (Window, Frame.Accessibility);
      Session.Publish (Other, Frame.Accessibility);
      Assert (Session.Host_Publishes /= Before, "before Stop, a window's first tree is published");
      Session.Stop;
      Assert (Session.Published_Windows = 0, "Stop forgets every window");
      Before := Session.Host_Publishes;
      Session.Publish (Window, Frame.Accessibility);
      Assert (Session.Published_Windows = 0, "a frame drawn after Stop is not published");
      Session.Set_Active (Window);
      Assert (Session.Active_Window = Guikit.Accessibility.No_Window,
              "a window made active after Stop is not announced as active");
      Session.Forget (Window);
      Session.Forget (Other);
      Assert (Session.Published_Windows = 0 and then Session.Active_Window = Guikit.Accessibility.No_Window,
              "closing a window after Stop leaves nothing published");
      Files_Suite.Support.Assert_Equal
        (Session.Host_Publishes, Before,
         "after Stop, drawing, activating and closing windows hand the host no tree");
   exception
      when others =>
         Session.Stop;
         raise;
   end Test_A11y_Stop_Is_Final;

with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  After the session's Stop, a window that still draws or closes does not
   --  register the application with the screen reader again.
   procedure Test_A11y_Stop_Is_Final (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame  : constant Frame_Commands := Build_Frame_Commands
        (Sample_Snapshot (2, Files.Preference_Types.Small_Icons), Width => 800, Height => 600, Line_Height => 20);
      Window : constant Files.Application.Window_Key := Files.Application.Accessibility.New_Window_Key;
      use type Files.Application.Window_Key;
      Other  : constant Files.Application.Window_Key := Files.Application.Accessibility.New_Window_Key;
      Before : Natural;
   begin
      --  Two windows published before Stop: each first tree goes to the
      --  provider, so the count below would see one after it.
      Files.Application.Accessibility.Start;
      Before := Files.Application.Accessibility.Testing.Provider_Publishes;
      Files.Application.Accessibility.Publish (Window, Frame);
      Files.Application.Accessibility.Publish (Other, Frame);
      Assert (Files.Application.Accessibility.Testing.Provider_Publishes /= Before,
              "before Stop, a window's first tree is published");
      Files.Application.Accessibility.Stop;
      Assert (Files.Application.Accessibility.Testing.Published_Windows = 0, "Stop forgets every window");
      Before := Files.Application.Accessibility.Testing.Provider_Publishes;
      Files.Application.Accessibility.Publish (Window, Frame);
      Assert (Files.Application.Accessibility.Testing.Published_Windows = 0,
              "a frame drawn after Stop is not published");
      Files.Application.Accessibility.Set_Active (Window);
      Assert (Files.Application.Accessibility.Testing.Active_Window = 0,
              "a window made active after Stop is not announced as active");
      Files.Application.Accessibility.Forget (Window);
      Files.Application.Accessibility.Forget (Other);
      Assert (Files.Application.Accessibility.Testing.Published_Windows = 0
                and then Files.Application.Accessibility.Testing.Active_Window = 0,
              "closing a window after Stop leaves nothing published");
      Files_Suite.Support.Assert_Equal
        (Files.Application.Accessibility.Testing.Provider_Publishes, Before,
         "after Stop, drawing, activating and closing windows hand the provider no tree");
   exception
      when others =>
         Files.Application.Accessibility.Stop;
         raise;
   end Test_A11y_Stop_Is_Final;

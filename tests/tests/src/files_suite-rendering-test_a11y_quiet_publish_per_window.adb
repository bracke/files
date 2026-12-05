with Files.Application.Window_Policy;
with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  While no assistive technology listens, each window's changed tree is
   --  published at most once per quiet interval, counted per window: one
   --  window that changes every frame does not keep another's waiting.
   procedure Test_A11y_Quiet_Publish_Per_Window (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Accessibility renames Files.Application.Accessibility;

      function Frame_Of (Count : Positive) return Frame_Commands is
        (Build_Frame_Commands
           (Sample_Snapshot (Count, Files.Preference_Types.Small_Icons),
            Width => 800, Height => 600, Line_Height => 20));

      Two    : constant Frame_Commands := Frame_Of (2);
      Three  : constant Frame_Commands := Frame_Of (3);
      Four   : constant Frame_Commands := Frame_Of (4);
      Busy   : constant Files.Application.Window_Key := Files.Application.New_Window_Key;
      Quiet  : constant Files.Application.Window_Key := Files.Application.New_Window_Key;
      Before : Natural;

      --  Whether the provider was handed a tree since Before.
      function Published return Boolean is (Accessibility.Testing.Provider_Publishes /= Before);
   begin
      Accessibility.Start;
      --  Whatever listens on this host, the quiet interval is checked.
      Accessibility.Testing.Ignore_Listeners (True);
      --  A window's first tree is published at once.
      Before := Accessibility.Testing.Provider_Publishes;
      Accessibility.Publish (Busy, Two);
      Assert (Published, "the busy window's first tree goes to the provider");
      Before := Accessibility.Testing.Provider_Publishes;
      Accessibility.Publish (Quiet, Two);
      Assert (Published, "the quiet window's first tree goes to the provider");
      Files_Suite.Support.Assert_Equal (Accessibility.Testing.Published_Windows, 2, "both first trees published");
      --  The clock is not raced: the publish times are moved, an hour
      --  ahead so a slow runner is still inside the interval, then back
      --  past it.
      Accessibility.Testing.Shift_Publish_Times (3_600.0);
      Before := Accessibility.Testing.Provider_Publishes;
      Accessibility.Publish (Busy, Three);
      Assert (not Published, "a change within the quiet interval is not handed to the provider");
      Files_Suite.Support.Assert_Equal
        (Accessibility.Testing.Waiting_Windows, 1, "a change within the quiet interval waits");
      Accessibility.Testing.Shift_Publish_Times
        (-(3_600.0 + Files.Application.Window_Policy.Quiet_Publish_Interval + 0.1));
      --  The busy window's change goes out; the quiet window's, coming
      --  right after it, is due by its own interval too.
      Before := Accessibility.Testing.Provider_Publishes;
      Accessibility.Publish (Busy, Four);
      Files_Suite.Support.Assert_Equal
        (Accessibility.Testing.Waiting_Windows, 0, "a change after the quiet interval is published");
      Assert (Published, "the busy window's change goes to the provider, not dropped");
      Before := Accessibility.Testing.Provider_Publishes;
      Accessibility.Publish (Quiet, Three);
      Assert (Published, "the quiet window's change goes to the provider");
      Files_Suite.Support.Assert_Equal
        (Accessibility.Testing.Waiting_Windows, 0,
         "one window's publish does not hold back another window's change");
      Accessibility.Forget (Busy);
      Accessibility.Forget (Quiet);
      Accessibility.Testing.Ignore_Listeners (False);
      Accessibility.Stop;
   exception
      when others =>
         Accessibility.Testing.Ignore_Listeners (False);
         Accessibility.Stop;
         raise;
   end Test_A11y_Quiet_Publish_Per_Window;

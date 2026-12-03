with Files.Application.Windows.Testing;
separate (Files_Suite.Rendering)
   --  A screen reader's requests, once taken from its queue, are each
   --  answered in its own window's step of the event loop: window by
   --  window, each window's in the order they were asked for it, only in
   --  the window they are for, and one window's answer failing costs that
   --  window the rest of its answers this pass, never another window's --
   --  nor the other windows' keyboard, pointer and frame. (Taking them from
   --  the queue, Handle_All_Accessibility_Requests, is not driven here:
   --  only a platform bridge feeds A11ykit.Provider's queue, which offers
   --  a test no way in.)
   procedure Test_A11y_Requests_Per_Window (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Files_Suite.Support.Assert_Equal
        (Files.Application.Windows.Testing.Answers_With_A_Failing_Window, "1:1;2:2;2:4;",
         "each window answers its own requests in the order asked for it, and a failing window keeps its "
         & "failure to itself");
   end Test_A11y_Requests_Per_Window;

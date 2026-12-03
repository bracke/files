with Files.Application.Windows.Testing;
separate (Files_Suite.Rendering)
   --  A screen reader's requests are all taken from its queue, then each is
   --  answered in its own window's step of the event loop: in the order
   --  asked, only in the window it is for, and one window's answer failing
   --  costs that window the rest of its answers this pass, never another
   --  window's -- nor the other windows' keyboard, pointer and frame.
   procedure Test_A11y_Requests_Per_Window (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Files_Suite.Support.Assert_Equal
        (Files.Application.Windows.Testing.Answers_With_A_Failing_Window, "1:1;2:2;2:4;",
         "each request is answered in its own window, and a failing window keeps its failure to itself");
   end Test_A11y_Requests_Per_Window;

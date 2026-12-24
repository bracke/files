--  What the suite reaches of Files.Application.Windows.Watch that is not part of its interface.
package Files.Application.Windows.Watch.Testing is

   --  Carry on the jobs in the tabs and the pane not shown.
   --
   --  @param Runtime Window whose jobs to step.
   procedure Advance_Put_Away (Runtime : in out Runtime_Window);

end Files.Application.Windows.Watch.Testing;

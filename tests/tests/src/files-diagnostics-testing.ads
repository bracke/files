--  What the suite reaches of Files.Diagnostics that is not part of its interface.
package Files.Diagnostics.Testing is

   --  Take back Count event-loop failures a test caused on purpose.
   --
   --  @param Count How many to take back.
   procedure Forget_Event_Loop_Failures (Count : Natural);

end Files.Diagnostics.Testing;

--  Test-only access to Files.Jobs.Cleanup's retry delay scale: the suite
--  shortens the waits after a failed cleanup, in every helper it starts
--  too, so a test of the retry does not wait out the program's backoff.
package Files.Jobs.Cleanup.Testing is

   --  Set Retry_Delay_Scale from FILES_TEST_CLEANUP_DELAY_SCALE (a decimal
   --  above 0.0 and at most 1.0); unset or unreadable leaves it as it is.
   --  The suite sets the variable as it starts, so its helpers inherit it
   --  and call this as they start.
   procedure Install_From_Environment;

end Files.Jobs.Cleanup.Testing;

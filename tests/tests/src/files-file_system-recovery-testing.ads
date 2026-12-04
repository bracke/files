--  Test-only access to private subprograms of Files.File_System.Recovery, kept out of the program.
package Files.File_System.Recovery.Testing is

   --  A procedure a registry change calls when it finds the lock held
   --  (Acquired False) and once its wait took it (Acquired True).
   type Registry_Wait_Hook is access procedure (Acquired : Boolean);

   --  Set (null clears) the procedure a registry change calls when it finds
   --  the registry's lock held and is about to wait, and once it took it
   --  (Files.File_System.Recovery.Set_Registry_Wait_Hook).
   --
   --  @param Hook Procedure to call, or null.
   procedure Set_Registry_Wait_Hook (Hook : Registry_Wait_Hook);

end Files.File_System.Recovery.Testing;

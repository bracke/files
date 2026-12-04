package body Files.File_System.Recovery.Testing is

   procedure Set_Registry_Wait_Hook (Hook : Registry_Wait_Hook) is
   begin
      Files.File_System.Recovery.Set_Registry_Wait_Hook (Files.File_System.Recovery.Registry_Wait_Hook (Hook));
   end Set_Registry_Wait_Hook;

end Files.File_System.Recovery.Testing;

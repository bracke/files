package body Files.Drop_Events.Testing is

   function Pending_Count (Source : Drop_Event_Source) return Natural is
      Count : Natural := 0;
   begin
      for Drop of Source.Waiting loop
         Count := Count + Natural (Drop.Paths.Length);
      end loop;
      return Count;
   end Pending_Count;

end Files.Drop_Events.Testing;

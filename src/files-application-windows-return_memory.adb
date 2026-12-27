with Files.Application.Window_Policy;
with Hostkit.Memory_Footprint;
separate (Files.Application.Windows)
   --  Give the host back the memory the start and the windows' work freed,
   --  now and then (Window_Policy.Memory_Return_Due).
   procedure Return_Memory
     (Runtime_Windows : Runtime_Window_Vectors.Vector; State : in out Event_Loop_State)
   is
      Now   : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Shown : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   begin
      for Runtime of Runtime_Windows loop
         if Runtime.Presented_At > Shown then
            Shown := Runtime.Presented_At;
         end if;
      end loop;
      if not State.Memory_Timed then
         State.Memory_Timed := True;
         State.Memory_Since := Now;
      elsif Files.Application.Window_Policy.Memory_Return_Due
        (Now, Shown, State.Memory_Since, First => not State.Memory_Returned)
      then
         State.Memory_Returned := True;
         State.Memory_Since := Now;
         Hostkit.Memory_Footprint.Give_Back;
      end if;
   end Return_Memory;

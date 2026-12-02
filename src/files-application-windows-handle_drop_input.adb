separate (Files.Application.Windows)
   procedure Handle_Drop_Input
     (Runtime : in out Runtime_Window)
   is
      Result : Files.Interaction.Interaction_Result;
   begin
      if Runtime.Handle = null then
         return;
      end if;
      --  Left queued while an overlay owns the input, not lost.
      Files.Interaction.Import_Drops
        (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Runtime.Handle.Drop_Source, Result);
   end Handle_Drop_Input;

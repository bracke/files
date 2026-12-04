with Ada.Environment_Variables;

package body Files.Jobs.Cleanup.Testing is

   procedure Install_From_Environment is
      Text : constant String := Ada.Environment_Variables.Value ("FILES_TEST_CLEANUP_DELAY_SCALE", "");
   begin
      if Text /= "" then
         declare
            Scale : constant Duration := Duration'Value (Text);
         begin
            if Scale > 0.0 and then Scale <= 1.0 then
               Delay_Scale := Scale;
            end if;
         end;
      end if;
   exception
      when Constraint_Error =>
         null;
   end Install_From_Environment;

   function Backoff_Delay
     (Attempt             : Positive;
      Initial_Retry_Delay : Duration := 0.25;
      Maximum_Retry_Delay : Duration := 4.0) return Duration
   is (Files.Jobs.Cleanup.Backoff_Delay (Attempt, Initial_Retry_Delay, Maximum_Retry_Delay));

end Files.Jobs.Cleanup.Testing;

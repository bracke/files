with Files.Diagnostics;
with Files.Diagnostics.Testing;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with A11ykit.Provider;
with Files.Settings;
package body Files.Application.Windows.Testing is

   function Live_Display_Available return Boolean renames Files.Application.Windows.Live_Display_Available;

   function Vulkan_Runtime_Available return Boolean renames Files.Application.Windows.Vulkan_Runtime_Available;

   procedure Release_Window_Jobs
     (Model : in out Files.Model.Window_Model;
      Watch : in out Files.Refresh.Watch.Watch_Session)
     renames Files.Application.Windows.Release_Window_Jobs;

   function Runtime_Capabilities return Desktop_Capabilities
     renames Files.Application.Windows.Runtime_Capabilities;

   function Answers_With_A_Failing_Window return String is
      use type Files.Application.Accessibility.Window_Key;
      Windows  : Runtime_Window_Vectors.Vector;
      Waiting  : Addressed_Request_Vectors.Vector;
      Answered : Ada.Strings.Unbounded.Unbounded_String;

      procedure Perform (Runtime : in out Runtime_Window; Item : A11ykit.Provider.Request) is
      begin
         Ada.Strings.Unbounded.Append
           (Answered, Ada.Strings.Fixed.Trim (Runtime.A11y_Key'Image, Ada.Strings.Left) & ":"
            & Ada.Strings.Fixed.Trim (Item.Node'Image, Ada.Strings.Left) & ";");
         if Runtime.A11y_Key = 1 and then Item.Node = 1 then
            raise Program_Error with "a window's answer fails";
         end if;
      end Perform;
   begin
      for Key in Files.Application.Accessibility.Window_Key range 1 .. 2 loop
         declare
            Runtime : Runtime_Window;
         begin
            Runtime.A11y_Key := Key;
            Runtime.Settings := Files.Settings.Default_Settings;
            Windows.Append (Runtime);
         end;
      end loop;
      for Node in 1 .. 4 loop
         Waiting.Append
           (Addressed_Request'(Window  => (if Node mod 2 = 1 then 1 else 2),
                               Request => (Kind => A11ykit.Provider.Focus_Request, Node => Node, Bounds => <>)));
      end loop;
      declare
         Failures : constant Natural := Files.Diagnostics.Event_Loop_Failures;
      begin
         begin
            Answer_Accessibility_Requests (Windows, Waiting, Perform'Access);
         exception
            when others =>
               --  A failure that escaped the window's step is this test's
               --  own too: take its count back before it is reported, so
               --  the run's event-loop gate does not fail with no link here.
               Files.Diagnostics.Testing.Forget_Event_Loop_Failures (Files.Diagnostics.Event_Loop_Failures - Failures);
               raise;
         end;
         --  The failing window's step is noted once, and the count taken
         --  back: the failure was this test's own.
         if Files.Diagnostics.Event_Loop_Failures /= Failures + 1 then
            Ada.Strings.Unbounded.Append (Answered, "noted" & Natural'Image (Files.Diagnostics.Event_Loop_Failures
                                                                             - Failures) & ";");
         end if;
         Files.Diagnostics.Testing.Forget_Event_Loop_Failures (Files.Diagnostics.Event_Loop_Failures - Failures);
      end;
      return Ada.Strings.Unbounded.To_String (Answered);
   end Answers_With_A_Failing_Window;

end Files.Application.Windows.Testing;

with Files.Model;
with Files.Refresh.Watch;

--  What the suite reaches of Files.Application.Windows that is not part of its interface.
package Files.Application.Windows.Testing is

   --  Return whether a live desktop display appears available.
   --
   --  @return True when the environment advertises a display/session endpoint.
   function Live_Display_Available return Boolean;

   --  Return whether Vulkan support is advertised by GLFW.
   --
   --  @return True when GLFW reports Vulkan support after initialization.
   function Vulkan_Runtime_Available return Boolean;

   --  Stop a closing window's helpers without waiting for filesystem I/O
   --  (Files.Application.Windows.Release_Window_Jobs).
   --  @param Model Closing window whose transfer, operation and refresh sessions to release.
   --  @param Watch Closing window's native notification session to release.
   procedure Release_Window_Jobs
     (Model : in out Files.Model.Window_Model;
      Watch : in out Files.Refresh.Watch.Watch_Session);

   --  Return desktop runtime capabilities observable without opening a window.
   --
   --  @return Display, Vulkan, and smoke-test readiness flags.
   function Runtime_Capabilities return Desktop_Capabilities;

   --  Answer screen-reader requests for two windows (keys 1 and 2), asked
   --  in turn 1, 2, 1, 2 for nodes 1 to 4, through the event loop's
   --  per-window step (Answer_Accessibility_Requests), the first window's
   --  first answer raising: what was answered, "window:node;" in order.
   --
   --  @return The answers: "1:1;2:2;2:4;" when every request was taken
   --    and the failing window was kept from the other.
   function Answers_With_A_Failing_Window return String;

end Files.Application.Windows.Testing;

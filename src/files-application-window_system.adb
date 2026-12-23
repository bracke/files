with Interfaces.C;

with Glfw;

with Files.Diagnostics;
with Files.Environment;

package body Files.Application.Window_System is

   --  GLFW 3.4's names: the hint for which window system is used, and two of
   --  its values.
   GLFW_PLATFORM     : constant := 16#0005_0003#;
   GLFW_ANY_PLATFORM : constant := 16#0006_0000#;
   GLFW_PLATFORM_X11 : constant := 16#0006_0004#;

   procedure Init_Hint (Hint, Value : Interfaces.C.int)
     with Import, Convention => C, External_Name => "glfwInitHint";

   procedure Start is
      Major, Minor, Revision : Natural;
   begin
      Glfw.Version (Major, Minor, Revision);
      if not Asks_For_X11
        (Files.Environment.Value ("DISPLAY"), Files.Environment.Value ("WAYLAND_DISPLAY"), Major, Minor)
      then
         Glfw.Init;
         return;
      end if;
      Init_Hint (GLFW_PLATFORM, GLFW_PLATFORM_X11);
      begin
         Glfw.Init;
         Files.Diagnostics.Trace ("Files.Application.Window_System", "window-system=x11");
      exception
         when Glfw.Initialization_Exception =>
            --  No X server answers, or GLFW was built without X11.
            Files.Diagnostics.Trace ("Files.Application.Window_System", "window-system=any");
            Init_Hint (GLFW_PLATFORM, GLFW_ANY_PLATFORM);
            Glfw.Init;
      end;
   end Start;

end Files.Application.Window_System;

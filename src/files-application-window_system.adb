with Interfaces.C;

with Glfw;
with Glfw.Windows.Clipboard;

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

   --  GLFW 3.3's names for a window's class on X11, and 3.4's for its
   --  application id on Wayland, which 3.3 refuses.
   GLFW_X11_CLASS_NAME    : constant := 16#0002_4001#;
   GLFW_X11_INSTANCE_NAME : constant := 16#0002_4002#;
   GLFW_WAYLAND_APP_ID    : constant := 16#0002_6001#;

   procedure Window_Hint_String (Hint : Interfaces.C.int; Value : Interfaces.C.char_array)
     with Import, Convention => C, External_Name => "glfwWindowHintString";

   procedure Name_Windows is
      Name                   : constant Interfaces.C.char_array := Interfaces.C.To_C (Desktop_Name);
      Major, Minor, Revision : Natural;
   begin
      Window_Hint_String (GLFW_X11_CLASS_NAME, Name);
      Window_Hint_String (GLFW_X11_INSTANCE_NAME, Name);
      Glfw.Version (Major, Minor, Revision);
      if Major > 3 or else (Major = 3 and then Minor >= 4) then
         Window_Hint_String (GLFW_WAYLAND_APP_ID, Name);
      end if;
   end Name_Windows;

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

   function Clipboard_Text (Window : not null access Glfw.Windows.Window'Class) return String is
   begin
      return Glfw.Windows.Clipboard.Get (Window);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note_Event_Loop (Swallowed);
         return "";
   end Clipboard_Text;

end Files.Application.Window_System;

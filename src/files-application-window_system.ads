with Glfw.Windows;

--  Starting GLFW on the window system files works best with, and reading its
--  clipboard.
package Files.Application.Window_System is

   --  Start GLFW as Glfw.Init does. On a Wayland desktop that also serves X11
   --  programs (XWayland), GLFW 3.4 and later would choose Wayland, which
   --  tells no program where its windows are and takes no file dragged out of
   --  one (Hostkit.Drag_Out): files asks for X11 there, as GLFW 3.3 always
   --  uses, and starts on Wayland where X11 cannot be reached.
   --
   --  Raises Glfw.Initialization_Exception when no window system can be used.
   procedure Start;

   --  The name a desktop knows files' windows by: files.desktop's, less its
   --  ending, so the taskbar finds the program (its icon, its tasks and, on
   --  KDE, the user's places) for a window.
   Desktop_Name : constant String := "files";

   --  Have the windows created next carry Desktop_Name, as their class on
   --  X11 and their application id on Wayland; without it GLFW takes each
   --  window's title. To be called after the window hints are reset.
   procedure Name_Windows;

   --  The system clipboard's text. GLFW raises when it holds none, an image
   --  or nothing at all; here that is no text.
   --
   --  @param Window The window asking.
   --  @return The text, "" when there is none.
   function Clipboard_Text (Window : not null access Glfw.Windows.Window'Class) return String;

private

   --  Whether to ask GLFW for X11 rather than let it choose.
   --
   --  @param X11_Display What DISPLAY holds.
   --  @param Wayland_Display What WAYLAND_DISPLAY holds.
   --  @param Major GLFW's major version.
   --  @param Minor GLFW's minor version.
   --  @return True on a desktop serving both, with a GLFW that can choose.
   function Asks_For_X11
     (X11_Display, Wayland_Display : String; Major, Minor : Natural) return Boolean is
     (X11_Display /= "" and then Wayland_Display /= ""
      and then (Major > 3 or else (Major = 3 and then Minor >= 4)));

end Files.Application.Window_System;

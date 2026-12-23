package body Files.Application.Window_System.Testing is

   function Asks_For_X11
     (X11_Display, Wayland_Display : String; Major, Minor : Natural) return Boolean
      renames Files.Application.Window_System.Asks_For_X11;

end Files.Application.Window_System.Testing;

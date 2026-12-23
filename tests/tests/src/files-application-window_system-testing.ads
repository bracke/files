--  What the suite reaches of Files.Application.Window_System that is not part of its interface.
package Files.Application.Window_System.Testing is

   --  @param X11_Display What DISPLAY holds.
   --  @param Wayland_Display What WAYLAND_DISPLAY holds.
   --  @param Major GLFW's major version.
   --  @param Minor GLFW's minor version.
   --  @return Whether GLFW is asked for X11.
   function Asks_For_X11
     (X11_Display, Wayland_Display : String; Major, Minor : Natural) return Boolean;

end Files.Application.Window_System.Testing;

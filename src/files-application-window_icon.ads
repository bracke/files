with Glfw.Windows;

--  The files application's window icon, drawn from the SVG the packages
--  install (share/icons/hicolor/scalable/apps/files.svg). Where the window
--  system takes the icon from elsewhere (Wayland and the menu entry, macOS
--  and the .app, Windows and files.exe's own resource) GLFW ignores it.
--  X11 shows it.
package Files.Application.Window_Icon is

   --  Give Window the files icon.
   --
   --  @param Window GLFW window receiving the icon.
   procedure Set (Window : not null access Glfw.Windows.Window);

end Files.Application.Window_Icon;

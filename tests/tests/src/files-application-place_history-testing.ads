--  What the suite reaches of Files.Application.Place_History that is not part of its interface.
package Files.Application.Place_History.Testing is

   --  Whether a desktop's name is KDE's.
   --
   --  @param Desktops What XDG_CURRENT_DESKTOP holds.
   --  @return True when KDE is one of them.
   function Is_Kde (Desktops : String) return Boolean;

   --  What the program that sends the message is given.
   --
   --  @param Folder The folder's full path.
   --  @return The arguments, in order.
   function Message (Folder : String) return Files.Types.String_Vectors.Vector;

   --  What it is given to have files' folders forgotten.
   --
   --  @return The arguments, in order.
   function Forget_Message return Files.Types.String_Vectors.Vector;

end Files.Application.Place_History.Testing;

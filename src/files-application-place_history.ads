--  KDE's own record of the folders used last, by program: its taskbar shows
--  a program's under "Recent Places" in the menu of its button, as it shows
--  Dolphin's, and forgets them there when asked.
package Files.Application.Place_History is

   --  @return Whether this desktop keeps such a record and it can be told:
   --    then it, and not the desktop entry's actions, offers the folders.
   function Is_Kept return Boolean;

   --  Tell it that files showed Folder. Nothing is waited for or reported:
   --  a desktop that does not take it shows its menu without the folder.
   --
   --  @param Folder The folder's full path.
   procedure Note (Folder : String);

   --  Have it forget every folder files showed, as its own recent list is
   --  cleared; other programs' stay. Nothing is waited for or reported.
   procedure Forget;

private

   --  Whether a desktop's name is KDE's.
   --
   --  @param Desktops What XDG_CURRENT_DESKTOP holds: names apart by ":".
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

end Files.Application.Place_History;

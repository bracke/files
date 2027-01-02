with Files.Types;
with Files.UI_Types;

--  Hands files to the desktop's own programs (Files.Model.Handover), off the
--  user interface's thread: an e-mail's window on Windows returns only once
--  it is closed. One request a window at a time, told apart by its serial.
package Files.Application.Handover_Runner is

   --  Carry out Owner's request, or say what became of it.
   --
   --  @param Owner The window that asked.
   --  @param Serial What tells this request from the one before.
   --  @param What What to do.
   --  @param Paths The files.
   --  @param Ready Whether it is over.
   --  @param Done Whether the desktop took the files, when Ready.
   procedure Poll
     (Owner  : Window_Key;
      Serial : Natural;
      What   : Files.UI_Types.Handover_Kind;
      Paths  : Files.Types.String_Vectors.Vector;
      Ready  : out Boolean;
      Done   : out Boolean);

   --  Drop what Owner asked for: its window closed.
   --
   --  @param Owner The window.
   procedure Release (Owner : Window_Key);

end Files.Application.Handover_Runner;

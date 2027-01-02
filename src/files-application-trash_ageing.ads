with Files.Types;

--  Deletes what has been in the trash for longer than the settings keep it
--  (File_System.Trash.Delete_Older_Than), off the user interface's thread.
package Files.Application.Trash_Ageing is

   --  Have the trash looked through, or say what was deleted from it.
   --
   --  @param Owner The window that asks.
   --  @param Days How many days an item stays.
   --  @param Ready Whether it is over.
   --  @param Gone What was deleted, by its path in the trash, when Ready.
   procedure Poll
     (Owner : Window_Key;
      Days  : Positive;
      Ready : out Boolean;
      Gone  : out Files.Types.String_Vectors.Vector);

   --  Drop what Owner asked for: its window closed.
   --
   --  @param Owner The window.
   procedure Release (Owner : Window_Key);

end Files.Application.Trash_Ageing;

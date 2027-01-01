with Files.Media_Facts;

--  What the Details list's media columns show, read from the listed files off
--  the UI thread, several at a time. One worker task reads
--  (Files.Application.Background_Slots), a slot for each window.
package Files.Application.Media_Reader is

   --  What the files in Wanted say, asked for when it was not. An answer may
   --  leave out the last of them: a batch ends after a moment, so the list
   --  fills in as it is read.
   --
   --  @param Owner The window asking.
   --  @param Wanted The files; at least one.
   --  @param Found What was read, when Ready: at least one file's.
   --  @param Ready True when an answer was waiting; it is handed out once.
   procedure Poll
     (Owner  : Window_Key;
      Wanted : Files.Media_Facts.Target_Vectors.Vector;
      Found  : out Files.Media_Facts.Answer_Vectors.Vector;
      Ready  : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Media_Reader;

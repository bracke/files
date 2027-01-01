with Files.Sound_Types;

--  Whether a previewed music file or film can be played and how long it is, read off
--  the UI thread: some files are read to their end for it. One worker task
--  reads (Files.Application.Background_Slots), a slot for each window.
private package Files.Application.Sound_Reader is

   --  Owner's answer for Path at revision Stamp, asked for when it was not.
   --
   --  @param Owner The window asking.
   --  @param Path The file it previews.
   --  @param Film Whether that is a film.
   --  @param Stamp The file's revision as listed now.
   --  @param Info What the file says, when Ready.
   --  @param Ready True when an answer was waiting; it is handed out once.
   procedure Poll
     (Owner : Window_Key;
      Path  : String;
      Film  : Boolean;
      Stamp : String;
      Info  : out Files.Sound_Types.Sound_Info;
      Ready : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Sound_Reader;

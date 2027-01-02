with Files.Types;

--  How much a paste is to copy, added up off the UI thread: a folder among
--  its sources is walked for it. One worker task measures
--  (Files.Application.Background_Slots), a slot for each window.
private package Files.Application.Copy_Measurer is

   --  Owner's answer for Sources, asked for when it was not.
   --
   --  @param Owner The window asking.
   --  @param Sources What its paste copies; not empty.
   --  @param Bytes The size of it all, when Ready; 0 when that could not be told.
   --  @param Ready True when an answer was waiting; it is handed out once.
   procedure Poll
     (Owner   : Window_Key;
      Sources : Files.Types.String_Vectors.Vector;
      Bytes   : out Long_Long_Integer;
      Ready   : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Copy_Measurer;

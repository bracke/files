--  The lines of a text Quick Look holds only the beginning of, counted off
--  the UI thread: a long log is read whole for it. One worker task counts
--  (Files.Application.Background_Slots), a slot for each window; a request
--  names the file's revision as well as its path, as a decode's does
--  (Files.Application.Preview_Decoder).
package Files.Application.Line_Counter is

   --  Owner's count of the lines of Path at revision Stamp, asked for when
   --  it was not. A count is handed out once.
   --
   --  @param Owner The window asking.
   --  @param Path The text file it previews.
   --  @param Stamp The file's revision as listed now.
   --  @param Count How many lines it has, when Ready.
   --  @param Capped The count stopped at a limit; there are more.
   --  @param Ready True when a count was waiting; never for a file that
   --    could not be read.
   procedure Poll
     (Owner  : Window_Key;
      Path   : String;
      Stamp  : String;
      Count  : out Natural;
      Capped : out Boolean;
      Ready  : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Line_Counter;

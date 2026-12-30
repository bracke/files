--  Note what is open for a start after files did not end by itself
--  (Files.Session.Note_Open), every other second.
separate (Files.Application.Windows)
procedure Note_Session
  (Runtime_Windows : Runtime_Window_Vectors.Vector;
   Copy            : in out Files.Session.Running_Copy;
   Next            : in out Ada.Real_Time.Time)
is
   Now           : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
   Windows       : Files.Session.Window_Vectors.Vector;
   Settings_Path : Unbounded_String;
begin
   if Now < Next then
      return;
   end if;
   Next := Now + Ada.Real_Time.Seconds (2);
   if (for some Runtime of Runtime_Windows =>
         not Runtime.Restore_Tabs.Is_Empty or else not Runtime.Restore_Pane.Is_Empty)
   then
      --  A window still to open its session's tabs would be noted without them.
      return;
   end if;
   Open_Session (Runtime_Windows, Windows, Settings_Path);
   Files.Session.Note_Open (Copy, To_String (Settings_Path), Windows);
exception
   when Swallowed : others =>
      --  Only a start after a crash would miss it: the windows go on.
      Files.Diagnostics.Note_Event_Loop (Swallowed);
end Note_Session;

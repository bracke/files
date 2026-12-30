with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;

--  The windows and tabs kept for the next start: written when no browser
--  window would be left open, with every browser window going then (all of
--  them when files ends; with Closing_Only, those closing this pass, and
--  only when none stays open). A window closed while others stay is not
--  kept: files opens with those still open when it ends.
separate (Files.Application.Windows)
procedure Save_Session (Runtime_Windows : Runtime_Window_Vectors.Vector; Closing_Only : Boolean) is
   Windows       : Files.Session.Window_Vectors.Vector;
   Settings_Path : Unbounded_String;
begin
   if Closing_Only
     and then (for some Runtime of Runtime_Windows =>
                 Runtime.Handle /= null and then not Runtime.Closing
                 and then not Files.Model.Settings_Pane.Is_Window (Runtime.Model)
                 and then not Files.Model.Quick_Look.Is_Window (Runtime.Model))
   then
      --  A browser window stays open: its end writes the session.
      return;
   end if;
   Open_Session (Runtime_Windows, Windows, Settings_Path);
   if not Windows.Is_Empty then
      Files.Session.Save (To_String (Settings_Path), Windows);
   end if;
end Save_Session;

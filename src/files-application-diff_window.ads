--  The diff window: two text files side by side with their changes, merged
--  change by change (Files.Diff_Frames says what is drawn and what the
--  input does). It is a process of its own, started as `files --diff A B`,
--  so it stays open beside the file browser and ends on its own.
package Files.Application.Diff_Window is

   --  When the command line is `--diff A B`, show that comparison until
   --  its window is closed.
   --
   --  @return True when the command line asked for it (and it has run).
   function Run_If_Requested return Boolean;

end Files.Application.Diff_Window;

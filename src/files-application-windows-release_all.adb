separate (Files.Application.Windows)
   procedure Release_All (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is
   begin
      --  Each window's scan ends with the window (Release_Window). What its
      --  closing saved (and took in from another process) goes to the
      --  windows not closed yet, whose own saves would write it back. They
      --  close next, all marked first: they only take it, starting no work.
      for Runtime of Runtime_Windows loop
         Runtime.Closing := True;
      end loop;
      Save_Session (Runtime_Windows, Closing_Only => False);
      for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
         Release_Window (Runtime_Windows (Index));
         Share_Settings_From (Runtime_Windows, Index, From => Index + 1);
      end loop;
      Runtime_Windows.Clear;
   end Release_All;

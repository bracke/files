separate (Check_All)
   procedure Check_Ada_Only_Tooling is
      Python_Errors : Natural := 0;

      procedure Scan_Python (Path : String) is
      begin
         if Project_Tools.Files.Directory_Exists (Path) then
            Project_Tools.Tree_Checks.Check_No_Generated_Python (Python_Errors, Path);
         end if;
      end Scan_Python;
      Walked : Natural := 0;
   begin
      Check_Ada_Only_Tooling_At_Project_Root;
      --  Every top-level folder, not a list of them: a folder added
      --  tomorrow is walked too. Python artifacts are found by the shared
      --  tree check over the same folders the inline scan covers.
      for Directory of Top_Level_Directories loop
         Check_Ada_Only_Tooling_In_Tree (To_String (Directory));
         Scan_Python (To_String (Directory));
         Walked := Walked + 1;
      end loop;
      if Walked < 6 then
         Report ("Check_Ada_Only_Tooling: walked only" & Walked'Image
                 & " top-level folders of " & Root & "; the walk is broken");
      end if;

      --  The shared check reports each artifact itself; they count here.
      Count_Problems (Python_Errors);
   end Check_Ada_Only_Tooling;

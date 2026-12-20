with Files.Folder_Size.Measuring;
with Files.Folder_Size.Measuring.Testing;
with Files.File_System_Types;
separate (Files_Suite.Info)
   procedure Test_Background_Folder_Size_Matches_Reference
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  A window's scan, as the model holds one.
      Scan : Files.Folder_Size.Session;
      Tree      : constant String := Join (Root, "tree");
      Deep      : constant String := Join (Join (Tree, "a"), "b");
      Reference : Files.File_System_Types.Directory_Size_Result;
      Path      : Ada.Strings.Unbounded.Unbounded_String;
      Result    : Files.File_System_Types.Directory_Size_Result;
      Available : Boolean := False;
      Taken     : Files.Folder_Size.Measurement_Vectors.Vector;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Deep);
      Ada.Directories.Create_Path (Join (Tree, "c"));
      --  4 files totalling 21 bytes across 3 nested directories (a, a/b, c).
      Write_Binary_File (Join (Tree, "root.txt"), "12345");            --  5 bytes
      Write_Binary_File (Join (Join (Tree, "a"), "mid.bin"), "0123456789");  --  10 bytes
      Write_Binary_File (Join (Deep, "leaf.dat"), "z");               --  1 byte
      Write_Binary_File (Join (Join (Tree, "c"), "note.md"), "hello"); --  5 bytes

      Reference := Files.File_System.Directory_Size (Tree);

      --  The walk reports its totals on the way: growing, a lower bound of
      --  the result, and marked usable for a caller that shows them.
      declare
         Calls : Natural := 0;
         Last  : Files.File_System_Types.Directory_Size_Result;
         Grew  : Boolean := True;
         Whole : Files.File_System_Types.Directory_Size_Result;

         procedure Seen (So_Far : Files.File_System_Types.Directory_Size_Result) is
         begin
            Calls := Calls + 1;
            Grew := Grew
              and then So_Far.Available
              and then So_Far.Total_Bytes >= Last.Total_Bytes
              and then So_Far.Item_Count > Last.Item_Count;
            Last := So_Far;
         end Seen;
      begin
         Whole := Files.File_System.Directory_Size (Tree, On_Progress => Seen'Access, Progress_Every => 1);
         Files_Suite.Support.Assert_Equal (Calls, Reference.Item_Count, "one report per entry when asked for each");
         Assert (Grew, "each report counts more entries and no fewer bytes than the last");
         Assert (Last.Total_Bytes <= Reference.Total_Bytes, "and none is past the whole");
         Files_Suite.Support.Assert_Equal
           (Whole.Total_Bytes, Reference.Total_Bytes, "reporting changes nothing of the result");
         Calls := 0;
         Whole := Files.File_System.Directory_Size (Tree, On_Progress => Seen'Access);
         Files_Suite.Support.Assert_Equal (Calls, 0, "a small folder is done before the first report is due");
      end;

      Files.Folder_Size.Measuring.Testing.Cancel (Scan);
      Files.Folder_Size.Measuring.Testing.Request (Scan, Tree);
      for Attempt in Polling loop
         Files.Folder_Size.Measuring.Step (Scan);
         Files.Folder_Size.Measuring.Testing.Take_All (Scan, Taken);
         Available := not Taken.Is_Empty;
         if Available then
            Path := Taken.First_Element.Path;
            Result := Taken.First_Element.Result;
         end if;
         exit when Available or else not Files.Folder_Size.Measuring.Testing.Is_Active (Scan);
      end loop;

      Assert (Available, "background scan produced a finished result");
      Files_Suite.Support.Assert_Equal
        (Ada.Strings.Unbounded.To_String (Path),
         Tree,
         "result path matches the requested root");
      Files_Suite.Support.Assert_Equal
        (Result.Available,
         Reference.Available,
         "background totals equal Directory_Size for the same tree: availability");
      Files_Suite.Support.Assert_Equal
        (Result.Total_Bytes,
         Reference.Total_Bytes,
         "background totals equal Directory_Size for the same tree: bytes");
      Files_Suite.Support.Assert_Equal
        (Result.File_Count,
         Reference.File_Count,
         "background totals equal Directory_Size for the same tree: files");
      Files_Suite.Support.Assert_Equal
        (Result.Item_Count,
         Reference.Item_Count,
         "background totals equal Directory_Size for the same tree: items");
      Files_Suite.Support.Assert_Equal
        (Result.Capped,
         Reference.Capped,
         "background totals equal Directory_Size for the same tree: capped");
      --  Independent check of the constructed tree: 4 files, 21 bytes,
      --  4 files + 3 directories = 7 visited items, within the guards.
      Assert (Reference.Available, "reference totals match the constructed tree: available");
      Files_Suite.Support.Assert_Equal (Reference.File_Count, 4, "reference totals match the constructed tree: files");
      Files_Suite.Support.Assert_Equal
        (Reference.Total_Bytes, 21, "reference totals match the constructed tree: bytes");
      Files_Suite.Support.Assert_Equal (Reference.Item_Count, 7, "reference totals match the constructed tree: items");
      Assert (not Reference.Capped, "reference totals match the constructed tree: not capped");
   end Test_Background_Folder_Size_Matches_Reference;

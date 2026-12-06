with Files.File_Types;
with Hostkit.Metadata;

separate (Files_Suite.Info)
   --  A file whose modification time Ada.Calendar cannot hold (touched to
   --  2400; a Windows FILETIME of 0) used to be listed as a failed metadata
   --  read: its mode and owner were never read, so the Permissions column was
   --  blank and Change Permissions refused it. It is now only undated.
   procedure Test_Undatable_File_Keeps_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  2400-01-01T00:00:00Z: past Ada.Calendar.Time's last year, 2399.
      --  ext4 and NTFS store it; APFS keeps signed nanoseconds since 1970 and
      --  ends in 2262, so there the file is dated to 1800 instead, before
      --  Ada.Calendar.Time's first year, 1901 (APFS reaches back to 1677).
      Year_2400 : constant Long_Long_Integer := 13_569_465_600;
      Year_1800 : constant Long_Long_Integer := -5_364_662_400;
      Folder    : constant String := Root & "/undatable";
      Path      : constant String := Folder & "/late.txt";

      function Load return Files.File_System.Item_Load_Result is
        (Files.File_System.Load_Item (Path, Files.File_Types.Default_Classification));
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Folder);
      Write_File (Path, "late");
      Assert (Hostkit.Metadata.Set_File_Times (Path, Year_2400, Year_2400), "the test can date a file to 2400");
      if Load.Item.Modified_Available then
         --  The volume could not hold 2400 and stored some other time.
         Assert
           (Hostkit.Metadata.Set_File_Times (Path, Year_1800, Year_1800),
            "the test can date a file to 1800 where 2400 does not fit");
      end if;
      declare
         Loaded : constant Files.File_System.Item_Load_Result := Load;
      begin
         Assert (Loaded.Success, "an undatable file still loads");
         Assert (not Loaded.Item.Modified_Available, "it has no modification time to show");
         Assert (not Loaded.Item.Metadata_Error, "it is not a failed metadata read");
         Assert (Loaded.Item.Mode_Available, "its mode is still read");
         Assert (Length (Loaded.Item.Permissions) > 0, "so its permissions show");
         Assert (Loaded.Item.Size_Available and then Loaded.Item.Size > 0, "and its size");
      end;

      --  An entry that can be neither dated nor described is still a failed
      --  read: a file gone between the listing and the stat.
      Ada.Directories.Delete_File (Path);
      declare
         Loaded : constant Files.File_System.Item_Load_Result :=
           Files.File_System.Load_Item (Path, Files.File_Types.Default_Classification);
      begin
         Assert (not Loaded.Success or else Loaded.Item.Metadata_Error, "a vanished file is no undated item");
      end;
      Reset_Root;
   exception
      when others =>
         Reset_Root;
         raise;
   end Test_Undatable_File_Keeps_Metadata;

with Ada.Calendar;
with Ada.Directories;
with Files.Timing;

separate (Files.File_System.Embedded_Pictures.Archived_Picture)
procedure Try_Solid_Page is
   use type Ada.Directories.File_Size;
   use type Interfaces.Unsigned_64;
   use type Zlib.Status_Code;

   --  A page may be packed with all the others, and those may unpack to any
   --  size: a book past this shows its icon.
   Most   : constant := 128 * 1024 * 1024;
   Limits : constant Zlib.Archive_Limits :=
     (Max_Input_Bytes     => Most,
      Max_Entries         => 10_000,
      Max_Metadata_Bytes  => 16 * 1024 * 1024,
      Max_Entry_Bytes     => Max_Picture_Bytes,
      Max_Output_Bytes    => Most,
      Max_Memory_Bytes    => 512 * 1024 * 1024,
      Max_Temporary_Bytes => Most);

   --  A folder left there by a files that was stopped while it unpacked.
   function Reclaim (Folder : String) return Boolean is
   begin
      if not Files.Timing.Elapsed
               (Ada.Calendar.Clock, Files.IO.Fs_Primitives.Modification_Time (Folder), 24.0 * 3600.0)
      then
         return False;
      end if;
      Files.File_System.Support.Delete_Owned_Tree (Folder);
      return True;
   end Reclaim;

   Listed : Zlib.Status_Code;
begin
   if Files.IO.Fs_Primitives.Size (Path) > Most then
      return;
   end if;
   declare
      Pages : constant Zlib.Archive_Entry_Array := Zlib.List_Archive_File_Entries (Path, "", Listed);
      First : constant String := (if Listed = Zlib.Ok then Zlib.Entry_Path_Name (First_Page (Pages)) else "");
      Stage : constant String :=
        (if First = "" then ""
         else Files.IO.Private_Directories.Create_Numbered
                (Zip_Packages.Workplace (Path), "book-", Reclaim'Access));
   begin
      if Stage /= "" then
         Zlib.Extract_Archive_File_To_Directory (Path, Stage, "", Limits, Listed);
         if Listed = Zlib.Ok then
            Decode_Copy (Hostkit.Fs.Join (Stage, First));
         end if;
         Files.File_System.Support.Delete_Owned_Tree (Stage);
      end if;
   exception
      when others =>
         if Stage /= "" then
            Files.File_System.Support.Delete_Owned_Tree (Stage);
         end if;
         raise;
   end;
end Try_Solid_Page;

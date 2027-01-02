with Files.IO.Durability;
with Ada.Streams;
with Files.Diagnostics;
with GNAT.OS_Lib;
with Hostkit.Directory_Listing;
with Hostkit.Durability;
with Hostkit.Fs;
with Hostkit.Metadata_Copy;
with Hostkit.Regular_Files;
with Interfaces;

package body Files.File_System.Erasing is

   use Ada.Streams;
   use type Hostkit.Durability.Outcome;

   Zeros : constant Stream_Element_Array (1 .. Files.Types.IO_Chunk_Bytes) := [others => 0];

   function Given_Up (Stop : access function return Boolean) return Boolean is (Stop /= null and then Stop.all);

   function Overwrite_File (Path : String; Stop : access function return Boolean) return Boolean is
      use type GNAT.OS_Lib.File_Descriptor;
      use type Interfaces.Unsigned_64;
      Facts      : constant Hostkit.Metadata_Copy.Snapshot := Hostkit.Metadata_Copy.Capture (Path);
      Descriptor : GNAT.OS_Lib.File_Descriptor;
      Left       : Long_Long_Integer;
      Written    : Integer;
   begin
      if not Hostkit.Metadata_Copy.Is_Available (Facts) then
         return False;
      elsif Hostkit.Metadata_Copy.Link_Count (Facts) > 1 then
         return True;
      end if;
      Descriptor := Hostkit.Regular_Files.Open_In_Place (Path);
      if Descriptor = GNAT.OS_Lib.Invalid_FD then
         return False;
      end if;
      Left := Long_Long_Integer (GNAT.OS_Lib.File_Length64 (Descriptor));
      while Left > 0 loop
         Written :=
           (if Given_Up (Stop) then 0
            else GNAT.OS_Lib.Write
                   (Descriptor, Zeros'Address, Integer (Long_Long_Integer'Min (Left, Zeros'Length))));
         if Written <= 0 then
            GNAT.OS_Lib.Close (Descriptor);
            return False;
         end if;
         Left := Left - Long_Long_Integer (Written);
      end loop;
      return Synced : constant Boolean :=
        Files.IO.Durability.Sync_Descriptor (Integer (Descriptor), Path) /= Hostkit.Durability.Failed
      do
         GNAT.OS_Lib.Close (Descriptor);
      end return;
   end Overwrite_File;

   function Overwrite_Folder (Path : String; Stop : access function return Boolean) return Boolean is
      Entries : Hostkit.Directory_Listing.Entry_Vectors.Vector;
   begin
      if not Hostkit.Directory_Listing.List (Path, Entries) then
         return False;
      end if;
      return
        (for all Found of Entries =>
           Found.Name in "." | ".." or else Overwrite (Hostkit.Fs.Join (Path, Found.Name), Stop));
   end Overwrite_Folder;

   function Overwrite
     (Path : String;
      Stop : access function return Boolean := null) return Boolean is
   begin
      if Given_Up (Stop) then
         return False;
      elsif Hostkit.Fs.Is_Link (Path) then
         return True;
      end if;
      case Hostkit.Fs.Kind_Of (Path) is
         --  refusal-safe: one that is not seen is not erased, and that is said
         when Hostkit.Fs.Missing_Entry       => return False;
         when Hostkit.Fs.Special_File_Entry  => return True;
         when Hostkit.Fs.Ordinary_File_Entry => return Overwrite_File (Path, Stop);
         when Hostkit.Fs.Directory_Entry     => return Overwrite_Folder (Path, Stop);
      end case;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.File_System.Erasing.Overwrite");
         return False;
   end Overwrite;

end Files.File_System.Erasing;

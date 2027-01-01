with Files.File_System.Readable_Text;
with Files.Types;

--  What an archive holds, as the text Quick Look shows of one: a line for each
--  file and folder in it, with its size, below the folder it lies in. Nothing
--  is extracted, and nothing a name says is done.
package Files.Operations.Archives.Listing is

   --  Read an archive's catalogue: a ZIP, 7z, RAR, ISO 9660 or cpio
   --  archive, or a tar, as it is or compressed with gzip or Zstandard. A
   --  compressed tar is read through for it, for some seconds at most.
   --
   --  @param Path The archive.
   --  @return Its lines and how many entries there are; none for a file that
   --    is no such archive, or whose catalogue is encrypted.
   function Read (Path : String) return Files.File_System.Readable_Text.Text_Read;

   --  The files and folders in an archive that can be extracted.
   --
   --  @field Read Whether its catalogue could be read.
   --  @field Names Each one's path in it ('/' between folders), a folder's
   --    with '/' at its end whether the archive lists it or not; sorted.
   type Entry_Names is record
      Read  : Boolean := False;
      Names : Files.Types.String_Vectors.Vector;
   end record;

   --  @param Path An archive (Files.File_Types.Is_Extractable_Archive).
   --  @return What is in it. A compressed tar is read through for it, for
   --    some seconds at most.
   function Names_In (Path : String) return Entry_Names;

end Files.Operations.Archives.Listing;

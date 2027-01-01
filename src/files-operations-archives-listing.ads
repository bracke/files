with Files.File_System.Readable_Text;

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

end Files.Operations.Archives.Listing;

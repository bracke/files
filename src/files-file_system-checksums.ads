with Files.Types;

--  A file's SHA-256, read in chunks: what the info pane shows once asked.
package Files.File_System.Checksums is

   --  A checksum read, or why not.
   type Checksum is record
      --  The file was read to its end.
      Read : Boolean := False;
      --  Its SHA-256 as 64 lower-case hex digits, when Read.
      Hex  : Files.Types.UString;
   end record;

   --  Path's SHA-256. A link is not followed, and a folder or a device is
   --  not read.
   --
   --  @param Path A regular file.
   --  @return Its checksum; Read False when it could not be read.
   function SHA256_Of (Path : String) return Checksum;

end Files.File_System.Checksums;

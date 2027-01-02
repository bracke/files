with Files.Types;

--  A file's SHA-256, read in chunks: what the info pane shows once asked.
package Files.File_System.Checksums is

   --  A checksum read, or why not.
   type Checksum is record
      --  The file was read to its end.
      Read : Boolean := False;
      --  Its checksum as lower-case hex digits, when Read.
      Hex  : Files.Types.UString;
   end record;

   --  Path's SHA-256. A link is not followed, and a folder or a device is
   --  not read.
   --
   --  @param Path A regular file.
   --  @param Up_To Only this many bytes from the start on; 0 for the whole file.
   --  @param Stop Asked between two reads whether to give up, or null.
   --  @return Its checksum; Read False when it could not be read, or it was
   --    given up.
   function SHA256_Of
     (Path  : String;
      Up_To : Natural := 0;
      Stop  : access function return Boolean := null) return Checksum;

   --  Path's checksum of the kind that has Hex_Length digits: MD5, SHA-1,
   --  SHA-256, SHA-384 or SHA-512. Read as SHA256_Of reads.
   --
   --  @param Path A regular file.
   --  @param Hex_Length 32, 40, 64, 96 or 128.
   --  @return Its checksum; Read False when it could not be read.
   function Checksum_Of (Path : String; Hex_Length : Positive) return Checksum
     with Pre => Hex_Length in 32 | 40 | 64 | 96 | 128;

end Files.File_System.Checksums;

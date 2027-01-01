--  The text of a whole file, through whatever in it is compressed: gzip,
--  zlib, bzip2, xz, lzma, Zstandard, LZ4 and compress streams and ZIP
--  members are found at any offset by what they begin with, 7z, RAR, CAB and
--  ISO archives too, and what they hold is looked through the same way.
package Files.Text_Extraction.Unpacking is

   --  What kept a file from being looked through whole.
   --  @field Unreadable It could not be opened or read to its end.
   --  @field Enciphered Something in it is encrypted.
   --  @field Cut_Short It unpacks to more than is looked through.
   type Shortfall is record
      Unreadable : Boolean := False;
      Enciphered : Boolean := False;
      Cut_Short  : Boolean := False;
   end record;

   --  Hand over the text of the file at Path.
   --
   --  @param Tables The character tables.
   --  @param Path The file, of any type.
   --  @param Scratch An existing folder of the caller's own, which archives
   --    are unpacked below.
   --  @param Put Takes one piece of text, without a line end after it.
   --  @param Go_On Asked now and then; False ends the work.
   --  @param Missed What was not looked through.
   --  @param Skip_Page_Code Leave out a PDF's page descriptions: the caller
   --    has its pages' text.
   procedure Read
     (Tables         : Character_Tables;
      Path           : String;
      Scratch        : String;
      Put            : not null access procedure (Text : String);
      Go_On          : not null access function return Boolean;
      Missed         : out Shortfall;
      Skip_Page_Code : Boolean := False);

end Files.Text_Extraction.Unpacking;

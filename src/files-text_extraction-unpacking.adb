with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Unchecked_Deallocation;

with GNAT.OS_Lib;

with Hostkit.Fs;

with Zlib;

with Files.Diagnostics;
with Files.IO.Fs_Primitives;

package body Files.Text_Extraction.Unpacking is

   subtype Bytes is Zlib.Byte_Array;
   type Bytes_Access is access Bytes;
   procedure Free is new Ada.Unchecked_Deallocation (Bytes, Bytes_Access);

   --  Looked through at once: of a file, and of what a stream unpacks to.
   File_Part   : constant := 2 ** 29;
   Stream_Part : constant := 2 ** 26;

   --  All that one file's streams are unpacked to, and how deep they nest:
   --  some are made to unpack without end.
   Most_Unpacked : constant Long_Long_Integer := 2 ** 32;
   Most_Deep     : constant := 8;

   --  Less than this is what chance begins like a zlib stream.
   Least_Unpacked : constant := 24;

   procedure Read
     (Tables         : Character_Tables;
      Path           : String;
      Scratch        : String;
      Put            : not null access procedure (Text : String);
      Go_On          : not null access function return Boolean;
      Missed         : out Shortfall;
      Skip_Page_Code : Boolean := False) is separate;

end Files.Text_Extraction.Unpacking;

with Ada.Containers;
with Ada.Finalization;
with Ada.IO_Exceptions;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Audiolib;
with Audiolib.Pictures;
with Audiolib.Sources;
with Files.Diagnostics;
with Files.File_System.Content_Info;
with Files.File_System.Support;
with Files.File_System.Thumbnails;
with Files.File_Types;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;
with Files.IO.Private_Directories;
with Files.Name_Parts;
with Files.Text_Basics;
with Files.Text_Case;
with Guikit.Picture_Scaling;
with Guikit.Shared_Bytes;
with Hostkit.Fs;
with Interfaces;
with Zlib;

package body Files.File_System.Embedded_Pictures is
   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   --  Where a file keeps its picture: in a music file's tags, under a name of
   --  its own in a ZIP archive, as an e-book's package names its cover, or as
   --  its format lays it out. A comic book is its pages, the first its cover.
   type Holder is
     (No_Holder, Music, Open_Document, Office_Document, Apple_Document, Drawing, Cad_Model, Print_Model, Book,
      Comic_Book, Raw_Photo, Layered, Scene);

   --  By its name's extension; the filetype counts for a name without one, as
   --  Decode knows no other: sound of a kind no cover is read from (.wav) would
   --  be read whole, as an image, at every listing.
   function Holder_Of (Filetype, Name : String) return Holder is
      Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
      Mime      : constant String := (if Extension = "" then Files.Text_Case.To_Lower_Ascii (Filetype) else "");
   begin
      if Extension in "mp3" | "mp2" | "m4a" | "m4b" | "m4p" | "m4r" | "3ga" | "flac" | "ogg" | "oga" | "opus" | "spx"
                     | "caf"
        or else Files.Text_Basics.Starts_With (Mime, "audio/")
      then
         return Music;
      elsif Extension in "odt" | "ods" | "odp" | "odg" | "ott" | "ots" | "otp" | "otg"
        or else Files.Text_Basics.Starts_With (Mime, "application/vnd.oasis.opendocument.")
      then
         return Open_Document;
      elsif Extension in "kra" | "ora" or else Mime in "application/x-krita" | "image/openraster" then
         return Drawing;
      elsif Extension = "fcstd" then
         return Cad_Model;
      elsif Extension = "3mf" or else Mime = "model/3mf" then
         return Print_Model;
      elsif Extension = "epub" or else Mime = "application/epub+zip" then
         return Book;
      elsif Extension in "docx" | "xlsx" | "pptx" | "docm" | "xlsm" | "pptm" | "dotx" | "xltx" | "potx"
        or else Files.Text_Basics.Starts_With (Mime, "application/vnd.openxmlformats-officedocument.")
      then
         return Office_Document;
      elsif Extension in "pages" | "numbers" | "key" then
         return Apple_Document;
      elsif Extension in "cbz" | "cb7" then
         return Comic_Book;
      elsif Extension in "cr2" | "cr3" | "nef" | "nrw" | "arw" | "sr2" | "dng" | "raf" | "orf" | "rw2" | "pef" | "srw"
      then
         return Raw_Photo;
      elsif Extension in "psd" | "psb" or else Mime = "image/vnd.adobe.photoshop" then
         return Layered;
      elsif Extension = "blend" or else Mime = "application/x-blender" then
         return Scene;
      end if;
      return No_Holder;
   end Holder_Of;

   function May_Hold_Picture
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String)
      return Boolean is
     (Kind = Files.Types.Regular_File_Item and then Holder_Of (Filetype, Name) /= No_Holder);

   function Is_Picture_File (Name : String) return Boolean is
     (Files.File_Types.Normalized_Extension_Of (Name) in "psd" | "psb" | "ora");

   function Is_Text_Instead (Path : String) return Boolean is
     (Files.File_Types.Normalized_Extension_Of (Files.Name_Parts.Leaf_Of (Path))
        in "key" | "pages" | "numbers" | "blend"
      and then Content_Info.Content_Filetype (Path) = "text/plain");

   --  Reading numbers and bytes at places of a file.
   package Byte_Reader is
      subtype Byte_Array is Ada.Streams.Stream_Element_Array;

      type Reader is new Ada.Finalization.Limited_Controlled with record
         File : Ada.Streams.Stream_IO.File_Type;
         Size : Long_Long_Integer := 0;
      end record;

      procedure Open (Item : in out Reader; Path : String);

      overriding procedure Finalize (Item : in out Reader);

      --  Count bytes from Offset, 0 being the first; none when they are not
      --  all in the file.
      function Bytes (Item : in out Reader; Offset : Long_Long_Integer; Count : Natural) return Byte_Array;

      --  The number Width bytes hold at Offset; 0 when they are not in the file.
      function Number
        (Item : in out Reader; Offset : Long_Long_Integer; Width : Positive; Big_Endian : Boolean)
         return Long_Long_Integer;

      function Text (Data : Byte_Array) return String;
   end Byte_Reader;

   package body Byte_Reader is separate;

   --  Scale a picture down, smoothly, to fit a square of Max_Size; 0 leaves it.
   procedure Fit (Image : in out Files.Images.Decoded_Image; Max_Size : Natural) is separate;

   --  Turn a photo upright by its EXIF orientation: 3, 6 or 8.
   procedure Turn (Image : in out Files.Images.Decoded_Image; Orientation : Natural) is separate;

   --  The JPEG preview in a camera's raw file.
   function Camera_Preview (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is separate;

   --  A Photoshop file's finished picture, or its small preview where the
   --  picture is of a kind not read here.
   function Layered_Picture (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is separate;

   --  The preview a Blender scene was saved with.
   function Scene_Preview (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is separate;

   --  The cover in a music file's tags (audiolib).
   function Music_Cover (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is separate;

   --  A picture in a ZIP archive; Unpacked for a book that was itself in one.
   function Archived_Picture
     (Path     : String;
      Within   : Holder;
      Max_Size : Natural;
      Unpacked : Boolean := False)
      return Files.Images.Decoded_Image
   is separate;

   function Decode (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is
      Leaf   : constant String := Files.Name_Parts.Leaf_Of (Path);
      Within : constant Holder :=
        Holder_Of
          ((if Files.File_Types.Normalized_Extension_Of (Leaf) = "" then Content_Info.Content_Filetype (Path) else ""),
           Leaf);
   begin
      return
        (case Within is
            when No_Holder => Files.Images.Decode_Image_To_Pixels (Path, Max_Size),
            when Music     => Music_Cover (Path, Max_Size),
            when Raw_Photo => Camera_Preview (Path, Max_Size),
            when Layered   => Layered_Picture (Path, Max_Size),
            when Scene     => Scene_Preview (Path, Max_Size),
            when others    => Archived_Picture (Path, Within, Max_Size));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Embedded_Pictures");
         return (others => <>);
   end Decode;

end Files.File_System.Embedded_Pictures;

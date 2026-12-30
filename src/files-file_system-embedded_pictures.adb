with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;
with Audiolib;
with Audiolib.Pictures;
with Audiolib.Sources;
with Files.Diagnostics;
with Files.File_System.Content_Info;
with Files.File_System.Thumbnails;
with Files.File_Types;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;
with Files.IO.Private_Directories;
with Files.Name_Parts;
with Files.Text_Basics;
with Files.Text_Case;
with Hostkit.Fs;
with Interfaces;
with Zlib;

package body Files.File_System.Embedded_Pictures is
   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   --  Where a file keeps its picture: in a music file's tags, under a name of
   --  its own in a ZIP archive, or as an e-book's package names its cover.
   type Holder is (No_Holder, Music, Open_Document, Drawing, Cad_Model, Print_Model, Book);

   function Holder_Of (Filetype, Name : String) return Holder is
      Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
      Mime      : constant String := Files.Text_Case.To_Lower_Ascii (Filetype);
   begin
      if Extension in "mp3" | "m4a" | "m4b" | "flac" | "ogg" | "oga" | "opus"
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
      end if;
      return No_Holder;
   end Holder_Of;

   function May_Hold_Picture
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String)
      return Boolean is
     (Kind = Files.Types.Regular_File_Item and then Holder_Of (Filetype, Name) /= No_Holder);

   --  The cover in a music file's tags (audiolib).
   function Music_Cover (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is separate;

   --  A picture in a ZIP archive.
   function Archived_Picture
     (Path     : String;
      Within   : Holder;
      Max_Size : Natural)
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
            when others    => Archived_Picture (Path, Within, Max_Size));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Embedded_Pictures");
         return (others => <>);
   end Decode;

end Files.File_System.Embedded_Pictures;

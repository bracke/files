with Ada.Calendar;
with Ada.Containers.Vectors;
with Files.Text_Basics;
with Files.Text_Encoding;
with Files.IO.Fs_Primitives;
with Files.Environment;
with Files.Diagnostics;
with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;

with System;

with GNAT.OS_Lib;

with Files.File_Types;
with Files.Name_Parts;

with Hostkit.Fs;
with Files.Images;
with Interfaces;
with Files.File_Identities;
with Files.IO.Private_Directories;
with Ada.Characters;
with Ada.Containers.Ordered_Sets;
with Files.File_System.Content_Info;
with Files.File_System.Digests;

package body Files.File_System.Thumbnails is

   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Ada.Directories.File_Kind;
   use type Ada.Streams.Stream_Element_Offset;

   use type System.Address;
   use type Files.Types.Item_Kind;

   package Stream_IO renames Ada.Streams.Stream_IO;

   --  What Files.Images decodes, which bounds what is made here.
   Max_Source_Side   : constant := Files.Images.Max_Source_Side;
   Max_Source_Pixels : constant := Files.Images.Max_Source_Pixels;
   Max_Thumbnail_Dimension : constant Positive := Files.Images.Max_Decoded_Side;

   function Thumbnail_Extension
     (Source_Path : String)
      return String;

   function Sanitized_Thumbnail_Extension
     (Source_Path : String)
      return String;

   function Thumbnail_Path_Checksum
     (Source_Path : String)
      return Natural;

   function Thumbnail_Cache_Key
     (Source_Path : String)
      return String;

   --  Whether Name is one this cache writes ("thumb_", a key, "_", 64 hex
   --  digits, ".ppm"): what a listing and a prune count, so a foreign file
   --  in the cache directory counts against neither's cap.
   function Is_Thumbnail_Name (Name : String) return Boolean is
      Prefix : constant String := "thumb_";
      Suffix : constant String := ".ppm";
      Digest_First : constant Integer := Name'Last - Suffix'Length - 63;
   begin
      return Name'Length >= Prefix'Length + 1 + 1 + 64 + Suffix'Length
        and then Files.Text_Basics.Starts_With (Name, Prefix)
        and then Name (Name'Last - Suffix'Length + 1 .. Name'Last) = Suffix
        and then Name (Digest_First - 1) = '_'
        and then (for all Index in Digest_First .. Digest_First + 63 =>
          Name (Index) in '0' .. '9' | 'a' .. 'f');
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Thumbnails");
         return False;
   end Is_Thumbnail_Name;

   function Thumbnail_Extension
     (Source_Path : String)
      return String
   is separate;

   function Sanitized_Thumbnail_Extension
     (Source_Path : String)
      return String
   is separate;

   function Thumbnail_Path_Checksum
     (Source_Path : String)
      return Natural
   is separate;

   function Thumbnail_Cache_Key
     (Source_Path : String)
      return String
   is separate;

   Cache_Byte_Budget : constant Long_Long_Integer := 256 * 1024 * 1024;

   package Cache_Path_Sets is new Ada.Containers.Ordered_Sets
     (Element_Type => Unbounded_String);

   Max_Remembered_Cache_Paths : constant Natural := 256;

   protected Cache_Prune_Registry is
      procedure Claim (Path : String; Prune : out Boolean);
   private
      Seen : Cache_Path_Sets.Set;
   end Cache_Prune_Registry;

   protected body Cache_Prune_Registry is
      procedure Claim (Path : String; Prune : out Boolean) is
         Key : constant Unbounded_String := To_Unbounded_String (Path);
      begin
         if Seen.Contains (Key) then
            Prune := False;
         else
            Prune := True;
            --  Keep the registry itself bounded. Beyond the cap, pruning again
            --  is safer than retaining one attacker-controlled path forever.
            if Natural (Seen.Length) < Max_Remembered_Cache_Paths then
               Seen.Insert (Key);
            end if;
         end if;
      end Claim;
   end Cache_Prune_Registry;

   procedure Prune_Thumbnail_Cache
     (Cache_Directory : String;
      Budget_Bytes    : Long_Long_Integer;
      Max_Entries     : Positive := Max_Cache_Prune_Entries)
   is separate;

   procedure Prune_Cache_Once (Cache_Directory : String) is separate;

   function Default_Thumbnail_Cache_Directory
     (Fallback_Directory : String)
      return String
   is separate;

   function Thumbnail_Path_For
     (Source_Path      : String;
      Cache_Directory : String;
      Size            : Positive := Thumbnail_Size)
      return String is separate;

   function Is_Image_Item
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String;
      Icon_Id  : String)
      return Boolean
   is separate;

   function Is_Text_Item
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String)
      return Boolean
   is separate;

   function Clamp_Channel (Value : Natural) return Natural is separate;

   function File_Size_Signal (Source_Path : String) return Natural is separate;

   Max_Fast_Decode_Source_Bytes : constant Natural := 33_554_432;

   function Source_Fits_Fast_Decode (Source_Path : String) return Boolean is separate;

   --  Pixels: RGBA bytes, row-major, four per pixel (Files.Images'
   --  raster layout).
   procedure Write_Pixels_As_Ppm
     (Target_Path   : String;
      Size          : Positive;
      Pixels        : Files.Types.Byte_Vectors.Vector;
      Source_Width  : Natural;
      Source_Height : Natural)
   is separate;

   function Try_Write_Decoded_P3_Thumbnail
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is separate;

   function Try_Write_Decoded_Thumbnail
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is separate;

   --  One text page drawn at a time: each loads its own font renderer, and
   --  the text renderer is not known to be safe from several tasks at once.
   protected Text_Pages is
      entry Seize;
      procedure Release;
   private
      Busy : Boolean := False;
   end Text_Pages;

   protected body Text_Pages is
      entry Seize when not Busy is
      begin
         Busy := True;
      end Seize;

      procedure Release is
      begin
         Busy := False;
      end Release;
   end Text_Pages;

   --  The first bytes of the file at Source_Path as UTF-8, what a text page
   --  is drawn from: read as Quick Look and a content search read them, so a
   --  text in UTF-16 or an older encoding (Windows-1252) has its page too.
   function First_Text (Source_Path : String) return String is
      Max_Read : constant := 4_096;
      File   : Stream_IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. Max_Read);
      Last   : Ada.Streams.Stream_Element_Offset;
   begin
      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Source_Path);
      Stream_IO.Read (File, Buffer, Last);
      Stream_IO.Close (File);
      declare
         Raw : String (1 .. Natural (Last));
      begin
         for Index in Raw'Range loop
            Raw (Index) := Character'Val (Buffer (Ada.Streams.Stream_Element_Offset (Index)));
         end loop;
         return Files.Text_Encoding.Searchable_Text (Raw, Complete => Raw'Length < Max_Read);
      end;
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end First_Text;

   --  Whether a file starting with Bytes may be a text: not when it is empty
   --  or holds a control byte but tab, form feed and the line ends.
   function Reads_As_Text (Bytes : String) return Boolean is
     (Bytes /= ""
      and then (for all C of Bytes =>
                  Character'Pos (C) >= 32 or else C in ASCII.HT | ASCII.LF | ASCII.CR | ASCII.FF));

   function Try_Write_Text_Page
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is separate;

   function Is_Pdf_Item
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String)
      return Boolean
   is separate;

   function Is_Postscript_Instead (Path : String) return Boolean is
     (Files.File_Types.Normalized_Extension_Of (Files.Name_Parts.Leaf_Of (Path)) = "ai"
      and then Content_Info.Content_Filetype (Path) /= "application/pdf");

   --  A PDF's first page as its thumbnail (pdflib).
   function Try_Write_Pdf_Page
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is separate;

   --  The picture a file of another kind holds as its thumbnail.
   function Try_Write_Embedded_Picture
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is separate;

   function Is_Video_Item
     (Kind : Files.Types.Item_Kind;
      Name : String)
      return Boolean
   is separate;

   --  A video's frame as its thumbnail (videolib).
   function Try_Write_Video_Frame
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is separate;

   function Generate_Thumbnail
     (Source_Path      : String;
      Cache_Directory : String;
      Size            : Positive := Thumbnail_Size)
      return Thumbnail_Result
   is separate;

   Max_Cached_Thumbnail_Bytes  : constant Natural := 16 * 1024 * 1024;

   Max_Legacy_Thumbnail_Bytes  : constant Natural := 1 * 1024 * 1024;

   Max_Cached_Thumbnail_Pixels : constant Natural := 2_048 * 2_048;

   function Load_Cached_Thumbnail
     (Path : String)
      return Cached_Thumbnail;

   function Load_Cached_Thumbnail
     (Path : String)
      return Cached_Thumbnail
   is separate;

   function Should_Auto_Generate_Thumbnail
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String;
      Icon_Id  : String)
      return Boolean is separate;

   function List_Thumbnail_Cache
     (Cache_Directory : String;
      Max_Entries     : Positive := Max_Cache_Prune_Entries)
      return Cache_Index is separate;

   protected Cache_Index_Memo is
      function Holds (Directory : String; Stamp : Ada.Calendar.Time) return Boolean;
      function Contains (Name : String) return Boolean;
      procedure Keep (Directory : String; Stamp : Ada.Calendar.Time; Index : Cache_Index);
   private
      Kept_Directory : Unbounded_String;
      Kept_Stamp     : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Kept_Index     : Cache_Index;
      Valid          : Boolean := False;
   end Cache_Index_Memo;

   protected body Cache_Index_Memo is
      function Holds (Directory : String; Stamp : Ada.Calendar.Time) return Boolean is
      begin
         return Valid and then To_String (Kept_Directory) = Directory and then Kept_Stamp = Stamp;
      end Holds;

      function Contains (Name : String) return Boolean is
        (Valid and then Kept_Index.Names.Contains (Name));

      procedure Keep (Directory : String; Stamp : Ada.Calendar.Time; Index : Cache_Index) is
      begin
         Kept_Directory := To_Unbounded_String (Directory);
         Kept_Stamp := Stamp;
         Kept_Index := Index;
         Valid := True;
      end Keep;
   end Cache_Index_Memo;

   function Index_Thumbnail_Cache (Cache_Directory : String) return Cache_Index is separate;

   function Cache_Holds (Index : Cache_Index; Name : String) return Boolean is
     (if Index.Shared then Cache_Index_Memo.Contains (Name) else Index.Names.Contains (Name));

   function Thumbnail_For_Item
     (Full_Path       : String;
      Kind            : Files.Types.Item_Kind;
      Filetype        : String;
      Name            : String;
      Icon_Id         : String;
      Cache_Directory : String;
      Thumbnail_Path  : String;
      Cached          : Cache_Index)
      return Cached_Thumbnail
   is separate;

end Files.File_System.Thumbnails;

with Files.Images;
with Files.Environment;
with Files.Diagnostics;
with Ada.Streams;
with Ada.Strings.Unbounded;

with Guikit.Text;
with Hostkit.Fs;

--  Font discovery itself is Guikit.Fonts' -- the known locations, the folder
--  scan, the loadability test and the coverage score are shared with every
--  guikit application. What is the file manager's own is where the host keeps
--  its fonts (Hostkit's answer, which on Windows is the Fonts known folder),
--  the FILES_FONT_PATH override, and the PNG decoder that lets the chain
--  include the bitmap colour emoji fonts.
package body Files.Fonts is
   use Ada.Strings.Unbounded;

   --  The host's font folders, the system's first.
   function Font_Directories return Guikit.Text.Font_Path_Vectors.Vector is
      Result : Guikit.Text.Font_Path_Vectors.Vector;
   begin
      for Folder of Hostkit.Fs.Font_Directories loop
         Result.Append (To_String (Folder));
      end loop;
      return Result;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Fonts");
         return Result;
   end Font_Directories;

   --  The two halves of Textrender's colour glyph seam, in the shape it asks
   --  for. A colour emoji is a PNG inside the font file; Textrender hands out
   --  the bytes and will not decode them, because decoding PNG means an inflate
   --  implementation and several applications link it without wanting one.
   --  files already decodes images for thumbnails, so it has the answer.

   function As_Stream_Elements
     (Data : Textrender.Encoded_Image)
      return Ada.Streams.Stream_Element_Array;

   function As_Stream_Elements
     (Data : Textrender.Encoded_Image)
      return Ada.Streams.Stream_Element_Array
   is
      Bytes : Ada.Streams.Stream_Element_Array
        (1 .. Ada.Streams.Stream_Element_Offset (Data'Length));
   begin
      for Index in Data'Range loop
         Bytes (Ada.Streams.Stream_Element_Offset (Index - Data'First + 1)) :=
           Ada.Streams.Stream_Element (Data (Index));
      end loop;

      return Bytes;
   end As_Stream_Elements;

   function Colour_Glyph_Image_Extent
     (Data   : Textrender.Encoded_Image;
      Width  : out Natural;
      Height : out Natural)
      return Boolean is
   begin
      return Files.Images.Image_Bytes_Extent (As_Stream_Elements (Data), Width, Height);
   end Colour_Glyph_Image_Extent;

   function Decode_Colour_Glyph_Image
     (Data   : Textrender.Encoded_Image;
      Width  : Natural;
      Height : Natural;
      Pixels : out Textrender.Rgba_Buffer)
      return Boolean
   is
      Decoded : constant Files.Images.Decoded_Image :=
        Files.Images.Decode_Image_Bytes (As_Stream_Elements (Data));
   begin
      Pixels := [others => 0];

      --  The size was promised by Colour_Glyph_Image_Extent before the buffer was sized, so
      --  a decode that disagrees with it would write off the end.
      if not Decoded.Available
        or else Decoded.Width /= Width
        or else Decoded.Height /= Height
        or else Natural (Decoded.Pixels.Length) /= Width * Height * 4
      then
         return False;
      end if;

      --  Byte_Vectors is indexed from 1, the buffer from 0.
      for Offset in 0 .. Natural (Decoded.Pixels.Length) - 1 loop
         exit when Pixels'First + Offset > Pixels'Last;
         Pixels (Pixels'First + Offset) :=
           Textrender.Alpha (Decoded.Pixels.Element (Offset + 1));
      end loop;

      return True;
   end Decode_Colour_Glyph_Image;

   --  Discovery asks the host for its font folders and loads each fallback
   --  candidate to probe it, so its answers are kept for the process: a
   --  window presents every frame with the primary, and every text renderer
   --  (each zoom size, each label height) loads the chain. A primary not
   --  found yet is not kept, so a font installed while files runs is found
   --  on a later try.
   protected Discovered is
      function Primary return String;
      function Fallbacks_Known return Boolean;
      function Fallbacks return Files.Types.String_Vectors.Vector;
      procedure Keep_Primary (Path : String);
      procedure Keep_Fallbacks (Paths : Files.Types.String_Vectors.Vector);
   private
      Primary_Path   : Unbounded_String;
      Chain          : Files.Types.String_Vectors.Vector;
      Chain_Is_Known : Boolean := False;
   end Discovered;

   protected body Discovered is
      function Primary return String is (To_String (Primary_Path));
      function Fallbacks_Known return Boolean is (Chain_Is_Known);
      function Fallbacks return Files.Types.String_Vectors.Vector is (Chain);

      procedure Keep_Primary (Path : String) is
      begin
         Primary_Path := To_Unbounded_String (Path);
      end Keep_Primary;

      procedure Keep_Fallbacks (Paths : Files.Types.String_Vectors.Vector) is
      begin
         Chain := Paths;
         Chain_Is_Known := True;
      end Keep_Fallbacks;
   end Discovered;

   --  The last font setting asked about, and its answer.
   protected Chosen_Font is
      procedure Look_Up (Chosen : String; Usable : out Boolean; Known : out Boolean);
      procedure Keep (Chosen : String; Usable : Boolean);
      procedure Families (List : out Guikit.Fonts.Font_Family_Vectors.Vector; Known : out Boolean);
      procedure Keep_Families (List : Guikit.Fonts.Font_Family_Vectors.Vector);
   private
      Last_Chosen  : Unbounded_String;
      Last_Usable  : Boolean := False;
      Has_Last     : Boolean := False;
      Listed       : Guikit.Fonts.Font_Family_Vectors.Vector;
      Listed_Known : Boolean := False;
   end Chosen_Font;

   protected body Chosen_Font is
      procedure Look_Up (Chosen : String; Usable : out Boolean; Known : out Boolean) is
      begin
         Known := Has_Last and then To_String (Last_Chosen) = Chosen;
         Usable := Known and then Last_Usable;
      end Look_Up;

      procedure Keep (Chosen : String; Usable : Boolean) is
      begin
         Last_Chosen := To_Unbounded_String (Chosen);
         Last_Usable := Usable;
         Has_Last := True;
      end Keep;

      procedure Families (List : out Guikit.Fonts.Font_Family_Vectors.Vector; Known : out Boolean) is
      begin
         List := Listed;
         Known := Listed_Known;
      end Families;

      procedure Keep_Families (List : Guikit.Fonts.Font_Family_Vectors.Vector) is
      begin
         Listed := List;
         Listed_Known := True;
      end Keep_Families;
   end Chosen_Font;

   function Font_Path_For (Chosen : String) return String is
      Usable, Known : Boolean;
   begin
      if Chosen = "" then
         return Default_Font_Path;
      end if;
      Chosen_Font.Look_Up (Chosen, Usable, Known);
      if not Known then
         Usable := Guikit.Fonts.Is_Loadable_Font (Chosen);
         Chosen_Font.Keep (Chosen, Usable);
      end if;
      return (if Usable then Chosen else Default_Font_Path);
   end Font_Path_For;

   function Monospace_Families return Guikit.Fonts.Font_Family_Vectors.Vector is
      List  : Guikit.Fonts.Font_Family_Vectors.Vector;
      Known : Boolean;
   begin
      Chosen_Font.Families (List, Known);
      if not Known then
         List := Guikit.Fonts.Monospace_Families (Font_Directories);
         Chosen_Font.Keep_Families (List);
      end if;
      return List;
   end Monospace_Families;

   function Default_Font_Path return String is
      Kept : constant String := Discovered.Primary;
   begin
      if Kept /= "" then
         return Kept;
      end if;
      declare
         Found : constant String :=
           Guikit.Fonts.Default_Font_Path
             (Font_Directories => Font_Directories,
              Override         => Files.Environment.Value ("FILES_FONT_PATH"));
      begin
         if Found /= "" then
            Discovered.Keep_Primary (Found);
         end if;
         return Found;
      end;
   end Default_Font_Path;

   function Fallback_Font_Paths return Files.Types.String_Vectors.Vector is
      Primary : constant String := Default_Font_Path;
      Result  : Files.Types.String_Vectors.Vector;
   begin
      if Discovered.Fallbacks_Known then
         return Discovered.Fallbacks;
      end if;
      for Path of Guikit.Fonts.Fallback_Font_Paths
        (Primary          => Primary,
         Font_Directories => Font_Directories,
         Colour_Bitmaps   => True)
      loop
         Result.Append (To_Unbounded_String (Path));
      end loop;
      --  The chain leaves out the primary, so it is kept only once the
      --  primary itself is.
      if Primary /= "" then
         Discovered.Keep_Fallbacks (Result);
      end if;
      return Result;
   end Fallback_Font_Paths;

end Files.Fonts;

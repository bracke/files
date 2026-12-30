with Ada.Strings.Fixed;
with Files.Text_Basics;
with Files.Text_Encoding;

separate (Files.File_System.Content_Info)
function Content_Filetype (Path : String) return String is
   Max_Read : constant := 4_096;
   Zip_Mark : constant String := "PK" & Character'Val (3) & Character'Val (4);

   Success, Complete : Boolean;
   Raw   : constant String := Read_Preview_Text (Path, Max_Read, Success, Complete);
   First : constant String (1 .. Raw'Length) := Raw;

   function Starts (Mark : String) return Boolean is (Files.Text_Basics.Starts_With (First, Mark));

   --  Whether Mark stands at Position, counted from 1.
   function Has (Position : Positive; Mark : String) return Boolean is
     (First'Last >= Position + Mark'Length - 1
      and then First (Position .. Position + Mark'Length - 1) = Mark);

   function Holds (Mark : String) return Boolean is (Ada.Strings.Fixed.Index (First, Mark) > 0);

   --  What a ZIP archive is: an OpenDocument file or an e-book names its type
   --  in a first entry "mimetype", stored as it is; an Office document is
   --  told by the folder its parts are in.
   function Zip_Type return String is
      Name_Start : constant := 31;
      Type_Start : constant := Name_Start + 8;
   begin
      if Has (Name_Start, "mimetypeapplication/") then
         for Last in Type_Start .. First'Last loop
            if First (Last) not in 'a' .. 'z' | '0' .. '9' | '.' | '-' | '+' | '/' then
               return First (Type_Start .. Last - 1);
            end if;
         end loop;
      elsif Holds ("word/") then
         return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
      elsif Holds ("xl/") then
         return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
      end if;
      return "application/zip";
   end Zip_Type;
begin
   if not Success then
      return "";
   elsif Starts (Zip_Mark) then
      return Zip_Type;
   elsif Starts ("%PDF-") then
      return "application/pdf";
   elsif Starts (Character'Val (16#89#) & "PNG") then
      return "image/png";
   elsif Starts (Character'Val (16#FF#) & Character'Val (16#D8#) & Character'Val (16#FF#)) then
      return "image/jpeg";
   elsif Starts ("GIF87a") or else Starts ("GIF89a") then
      return "image/gif";
   elsif Starts ("RIFF") and then Has (9, "WEBP") then
      return "image/webp";
   elsif Starts ("RIFF") and then Has (9, "WAVE") then
      return "audio/wav";
   elsif Starts ("RIFF") and then Has (9, "AVI") then
      return "video/x-msvideo";
   elsif Starts (Character'Val (16#1F#) & Character'Val (16#8B#)) then
      return "application/gzip";
   elsif Starts ("7z" & Character'Val (16#BC#) & Character'Val (16#AF#)) then
      return "application/x-7z-compressed";
   elsif Starts (Character'Val (16#FD#) & "7zXZ") then
      return "application/x-xz";
   elsif Starts (Character'Val (16#28#) & Character'Val (16#B5#) & Character'Val (16#2F#) & Character'Val (16#FD#))
   then
      return "application/zstd";
   elsif Starts ("8BPS") then
      return "image/vnd.adobe.photoshop";
   elsif Starts ("BLENDER") then
      return "application/x-blender";
   elsif Starts ("ID3") then
      return "audio/mpeg";
   elsif Has (5, "ftypM4A") or else Has (5, "ftypM4B") then
      return "audio/mp4";
   elsif Starts ("fLaC") then
      return "audio/flac";
   elsif Starts ("OggS") then
      return "audio/ogg";
   elsif Files.Text_Encoding.Looks_Binary (Files.Text_Encoding.Searchable_Text (First, Complete)) then
      return "application/octet-stream";
   end if;
   return "text/plain";
end Content_Filetype;

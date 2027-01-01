with Ada.Strings.Fixed;
with Files.Text_Basics;
with Files.Text_Case;
with Files.Text_Encoding;

separate (Files.File_System.Content_Info)
function Content_Filetype (Path : String; Runnable : Boolean := False) return String is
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
      elsif Holds ("/data.pkl") then
         return Files.File_Types.Pytorch_Model;
      elsif Holds ("word/") then
         return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
      elsif Holds ("xl/") then
         return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
      end if;
      return "application/zip";
   end Zip_Type;

   --  A compiled program of Linux, macOS (of one processor, either way round,
   --  or of several) or Windows, or a script that says what runs it.
   function Is_Program return Boolean is
     (Starts (Character'Val (16#7F#) & "ELF")
      or else Starts (Character'Val (16#FE#) & Character'Val (16#ED#) & Character'Val (16#FA#))
      or else (Has (2, Character'Val (16#FA#) & Character'Val (16#ED#) & Character'Val (16#FE#))
               and then First (1) in Character'Val (16#CE#) | Character'Val (16#CF#))
      or else Starts
                (Character'Val (16#CA#) & Character'Val (16#FE#) & Character'Val (16#BA#) & Character'Val (16#BE#))
      or else Starts ("MZ")
      or else Starts ("#!"));

   --  A web page: it opens with its document type or its first element.
   function Is_Html return Boolean is
      Mark : constant String := Character'Val (16#EF#) & Character'Val (16#BB#) & Character'Val (16#BF#);
      From : Positive := (if Starts (Mark) then Mark'Length + 1 else 1);
   begin
      while From <= First'Last and then First (From) in ' ' | ASCII.HT | ASCII.LF | ASCII.CR loop
         From := From + 1;
      end loop;
      declare
         Opening : constant String :=
           Files.Text_Case.To_Lower_Ascii (First (From .. Natural'Min (First'Last, From + 13)));
      begin
         return Opening = "<!doctype html"
           or else Files.Text_Basics.Starts_With (Opening, "<html>")
           or else Files.Text_Basics.Starts_With (Opening, "<html ");
      end;
   end Is_Html;
begin
   if not Success then
      return "";
   elsif Runnable and then Is_Program then
      return "application/x-executable";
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
   elsif Starts ("GGUF") then
      return Files.File_Types.Gguf_Model;
   --  The older formats of ggml, whose marks are numbers written backwards.
   elsif Starts ("lmgg") or else Starts ("tjgg") or else Starts ("fmgg") then
      return Files.File_Types.Ggml_Model;
   --  The length of a description in eight bytes, then the description, in JSON.
   elsif Has (5, [1 .. 4 => ASCII.NUL]) and then Has (9, "{""") then
      return Files.File_Types.Safetensors_Model;
   --  PyTorch before it packed its models in ZIP archives: a pickled number.
   elsif Starts (Character'Val (16#80#) & Character'Val (2) & Character'Val (16#8A#) & Character'Val (10) & "l"
                 & Character'Val (16#FC#) & Character'Val (16#9C#) & "F" & Character'Val (16#F9#))
   then
      return Files.File_Types.Pytorch_Model;
   elsif Starts (Character'Val (16#89#) & "HDF") then
      return "application/x-hdf5";
   elsif Starts (Character'Val (16#93#) & "NUMPY") then
      return "application/x-npy";
   elsif Starts ("PAR1") then
      return "application/x-parquet";
   --  Every packet of a transport stream is 188 bytes and starts with a G.
   elsif Starts ("G") and then Has (189, "G") and then Has (377, "G") and then Has (565, "G")
     and then Files.Text_Encoding.Looks_Binary (First)
   then
      return Files.File_Types.Transport_Stream;
   elsif Files.Text_Encoding.Looks_Binary (Files.Text_Encoding.Searchable_Text (First, Complete)) then
      return "application/octet-stream";
   elsif Is_Html then
      return "text/html";
   end if;
   return "text/plain";
end Content_Filetype;

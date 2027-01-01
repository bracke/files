with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Guikit.Utf8.Editing;
with Files.Name_Parts;
with Files.Text_Basics;
with Files.Text_Case;

package body Files.File_Types is

   function Trim_Name (Name : String) return String is
      First_Offset      : Natural := 0;
      Last_Content_Last : Natural := 0;
   begin
      if Name = "" then
         return "";
      end if;

      while First_Offset < Name'Length loop
         declare
            Separator_Length : constant Natural := Guikit.Utf8.Whitespace_Separator_Length (Name, First_Offset);
         begin
            exit when Separator_Length = 0;
            First_Offset := First_Offset + Separator_Length;
         end;
      end loop;

      if First_Offset >= Name'Length then
         return "";
      end if;

      declare
         Position : Natural := First_Offset;
      begin
         while Position < Name'Length loop
            declare
               Separator_Length : constant Natural := Guikit.Utf8.Whitespace_Separator_Length (Name, Position);
               Next_Position    : Natural := Position;
            begin
               if Separator_Length > 0 then
                  Next_Position := Position + Separator_Length;
               else
                  Next_Position := Guikit.Utf8.Editing.Next_Boundary (Name, Position);
                  if Next_Position <= Position then
                     Next_Position := Position + 1;
                  end if;
                  Last_Content_Last := Name'First + Next_Position - 1;
               end if;

               Position := Next_Position;
            end;
         end loop;
      end;

      if Last_Content_Last < Name'First + First_Offset then
         return "";
      end if;

      return Name (Name'First + First_Offset .. Last_Content_Last);
   end Trim_Name;

   --  The last component of Name, blanks around it trimmed: a path's
   --  trailing separators are dropped (Files.Name_Parts.Leaf_Of), as everywhere
   --  else a leaf is taken.
   function Leaf_Name (Name : String) return String is (Files.Name_Parts.Leaf_Of (Trim_Name (Name)));

   function Normalize_Extension (Extension : String) return String is
      Clean : constant String := Files.Text_Basics.Trim_Blanks (Extension);
   begin
      if Clean = "" then
         return "";
      elsif Clean (Clean'First) = '.' then
         if Clean'Length = 1 then
            return "";
         end if;
         return Files.Text_Case.To_Lower_Unicode
           (Files.Text_Basics.Trim_Blanks (Clean (Clean'First + 1 .. Clean'Last)));
      else
         return Files.Text_Case.To_Lower_Unicode (Clean);
      end if;
   end Normalize_Extension;

   --  Extensions classified without the settings naming them. The settings
   --  file lists the extensions Default_Classification seeds it with and is
   --  the authority on those; these are below it: an extension the file does
   --  not mention is one of these or unknown, and the file can still map any
   --  of them to something else.
   type Known_Extension is record
      Extension : Files.Types.UString;
      Filetype  : Files.Types.UString;
   end record;

   function Known (Extension, Filetype : String) return Known_Extension is
     ((Ada.Strings.Unbounded.To_Unbounded_String (Extension), Ada.Strings.Unbounded.To_Unbounded_String (Filetype)));

   Further_Extensions : constant array (Positive range <>) of Known_Extension :=
     [Known ("gif", "image/gif"),
      Known ("bmp", "image/bmp"),
      Known ("webp", "image/webp"),
      Known ("tif", "image/tiff"),
      Known ("tiff", "image/tiff"),
      Known ("ico", "image/x-icon"),
      Known ("csv", "text/csv"),
      Known ("html", "text/html"),
      Known ("htm", "text/html"),
      Known ("xhtml", "application/xhtml+xml"),
      Known ("css", "text/css"),
      Known ("scss", "text/x-scss"),
      Known ("sass", "text/x-sass"),
      Known ("less", "text/x-less"),
      Known ("js", "text/javascript"),
      Known ("py", "text/x-python"),
      Known ("c", "text/x-c"),
      Known ("h", "text/x-c"),
      Known ("sh", "text/x-shellscript"),
      Known ("toml", "text/x-toml"),
      Known ("yaml", "text/yaml"),
      Known ("yml", "text/yaml"),
      Known ("ini", "text/x-ini"),
      Known ("log", "text/x-log"),
      Known ("ogg", "audio/ogg"),
      Known ("flac", "audio/flac"),
      Known ("m4a", "audio/mp4"),
      Known ("mkv", "video/x-matroska"),
      Known ("webm", "video/webm"),
      Known ("mov", "video/quicktime"),
      Known ("avi", "video/x-msvideo"),
      Known ("7z", "application/x-7z-compressed"),
      Known ("rar", "application/x-rar-compressed"),
      Known ("xz", "application/x-xz"),
      Known ("bz2", "application/x-bzip2"),
      Known ("zst", "application/zstd"),
      Known ("tzst", "application/zstd"),
      Known ("doc", "application/msword"),
      Known ("odt", "application/vnd.oasis.opendocument.text"),
      Known ("xls", "application/vnd.ms-excel"),
      Known ("ods", "application/vnd.oasis.opendocument.spreadsheet"),
      Known ("odp", "application/vnd.oasis.opendocument.presentation"),
      Known ("epub", "application/epub+zip"),
      Known ("kra", "application/x-krita"),
      Known ("ora", "image/openraster"),
      Known ("3mf", "model/3mf"),
      Known ("opus", "audio/ogg"),
      Known ("oga", "audio/ogg"),
      Known ("m4b", "audio/mp4"),
      Known ("pptx", "application/vnd.openxmlformats-officedocument.presentationml.presentation"),
      Known ("psd", "image/vnd.adobe.photoshop"),
      Known ("psb", "image/vnd.adobe.photoshop"),
      Known ("cr2", "image/x-canon-cr2"),
      Known ("cr3", "image/x-canon-cr3"),
      Known ("nef", "image/x-nikon-nef"),
      Known ("nrw", "image/x-nikon-nrw"),
      Known ("arw", "image/x-sony-arw"),
      Known ("sr2", "image/x-sony-sr2"),
      Known ("dng", "image/x-adobe-dng"),
      Known ("raf", "image/x-fuji-raf"),
      Known ("orf", "image/x-olympus-orf"),
      Known ("rw2", "image/x-panasonic-rw2"),
      Known ("pef", "image/x-pentax-pef"),
      Known ("srw", "image/x-samsung-srw"),
      Known ("blend", "application/x-blender"),
      Known ("cbz", "application/vnd.comicbook+zip"),
      Known ("cb7", "application/x-cb7"),
      Known ("ai", "application/illustrator"),
      Known ("cc", "text/x-c++"),
      Known ("cpp", "text/x-c++"),
      Known ("cxx", "text/x-c++"),
      Known ("hpp", "text/x-c++"),
      Known ("java", "text/x-java"),
      Known ("rs", "text/x-rust"),
      Known ("go", "text/x-go"),
      Known ("ts", "text/x-typescript"),
      Known ("tsx", "text/x-typescript"),
      Known ("vue", "text/x-vue"),
      Known ("svelte", "text/x-svelte"),
      Known ("mjs", "text/javascript"),
      Known ("jsx", "text/javascript"),
      Known ("rb", "text/x-ruby"),
      Known ("php", "text/x-php"),
      Known ("lua", "text/x-lua"),
      Known ("pl", "text/x-perl"),
      Known ("swift", "text/x-swift"),
      Known ("kt", "text/x-kotlin"),
      Known ("cs", "text/x-csharp"),
      Known ("sql", "text/x-sql"),
      Known ("bash", "text/x-shellscript"),
      Known ("bat", "text/x-batch"),
      Known ("ps1", "text/x-powershell"),
      Known ("gpr", "text/x-gpr"),
      Known ("cfg", "text/x-ini"),
      Known ("conf", "text/x-ini"),
      Known ("deb", "application/vnd.debian.binary-package"),
      Known ("rpm", "application/x-rpm"),
      Known ("appimage", "application/vnd.appimage"),
      Known ("flatpak", "application/vnd.flatpak"),
      Known ("snap", "application/vnd.snap"),
      Known ("apk", "application/vnd.android.package-archive"),
      Known ("msi", "application/x-msi"),
      Known ("eml", "message/rfc822"),
      Known ("msg", "application/vnd.ms-outlook"),
      Known ("mbox", "application/mbox"),
      Known ("ppt", "application/vnd.ms-powerpoint"),
      Known ("mobi", "application/x-mobipocket-ebook"),
      Known ("azw3", "application/vnd.amazon.ebook"),
      Known ("cbr", "application/vnd.comicbook-rar"),
      Known ("ttf", "font/ttf"),
      Known ("otf", "font/otf"),
      Known ("ttc", "font/collection"),
      Known ("woff", "font/woff"),
      Known ("woff2", "font/woff2"),
      Known ("stl", "model/stl"),
      Known ("obj", "model/obj"),
      Known ("glb", "model/gltf-binary"),
      Known ("gltf", "model/gltf+json"),
      Known ("step", "model/step"),
      Known ("stp", "model/step"),
      Known ("fcstd", "application/x-freecad"),
      Known ("heic", "image/heic"),
      Known ("heif", "image/heif"),
      Known ("avif", "image/avif"),
      Known ("jxl", "image/jxl"),
      Known ("jp2", "image/jp2"),
      Known ("tga", "image/x-tga"),
      Known ("xcf", "image/x-xcf"),
      Known ("pcx", "image/x-pcx"),
      Known ("exr", "image/x-exr"),
      Known ("ppm", "image/x-portable-anymap"),
      Known ("pgm", "image/x-portable-anymap"),
      Known ("pbm", "image/x-portable-anymap"),
      Known ("xpm", "image/x-xpixmap"),
      Known ("mpg", "video/mpeg"),
      Known ("mpeg", "video/mpeg"),
      Known ("vob", "video/mpeg"),
      Known ("wmv", "video/x-ms-wmv"),
      Known ("flv", "video/x-flv"),
      Known ("m4v", "video/x-m4v"),
      Known ("3gp", "video/3gpp"),
      Known ("ogv", "video/ogg"),
      Known ("mts", "video/mp2t"),
      Known ("m2ts", "video/mp2t"),
      Known ("aac", "audio/aac"),
      Known ("wma", "audio/x-ms-wma"),
      Known ("aiff", "audio/aiff"),
      Known ("aif", "audio/aiff"),
      Known ("mid", "audio/midi"),
      Known ("midi", "audio/midi"),
      Known ("m4p", "audio/mp4"),
      Known ("m4r", "audio/mp4"),
      Known ("mp1", "audio/mpeg"),
      Known ("mp2", "audio/mpeg"),
      Known ("mpa", "audio/mpeg"),
      Known ("mka", "audio/x-matroska"),
      Known ("weba", "audio/webm"),
      Known ("aifc", "audio/aiff"),
      Known ("ape", "audio/x-ape"),
      Known ("wv", "audio/x-wavpack"),
      Known ("mpc", "audio/x-musepack"),
      Known ("tta", "audio/x-tta"),
      Known ("tak", "audio/x-tak"),
      Known ("dsf", "audio/x-dsf"),
      Known ("dff", "audio/x-dff"),
      Known ("ac3", "audio/ac3"),
      Known ("eac3", "audio/eac3"),
      Known ("amr", "audio/amr"),
      Known ("awb", "audio/amr-wb"),
      Known ("caf", "audio/x-caf"),
      Known ("w64", "audio/x-w64"),
      Known ("rf64", "audio/wav"),
      Known ("bwf", "audio/wav"),
      Known ("au", "audio/basic"),
      Known ("snd", "audio/basic"),
      Known ("spx", "audio/ogg"),
      Known ("ra", "audio/vnd.rn-realaudio"),
      Known ("voc", "audio/x-voc"),
      Known ("kar", "audio/midi"),
      Known ("xm", "audio/x-xm"),
      Known ("s3m", "audio/x-s3m"),
      Known ("gsm", "audio/gsm"),
      Known ("adts", "audio/aac"),
      Known ("3ga", "audio/3gpp"),
      Known ("aa", "audio/vnd.audible"),
      Known ("aax", "audio/vnd.audible.aax"),
      Known ("3g2", "video/3gpp2"),
      Known ("f4v", "video/mp4"),
      Known ("asf", "video/x-ms-asf"),
      Known ("m1v", "video/mpeg"),
      Known ("m2v", "video/mpeg"),
      Known ("m2t", "video/mp2t"),
      Known ("mpe", "video/mpeg"),
      Known ("mxf", "video/x-mxf"),
      Known ("divx", "video/x-msvideo"),
      Known ("rm", "video/vnd.rn-realvideo"),
      Known ("rmvb", "video/vnd.rn-realvideo"),
      Known ("mk3d", "video/x-matroska"),
      Known ("y4m", "video/x-yuv4mpeg"),
      Known ("ivf", "video/x-ivf"),
      Known ("qt", "video/quicktime"),
      Known ("h264", "video/h264"),
      Known ("tgz", "application/gzip-tar"),
      Known ("tbz2", "application/x-bzip2"),
      Known ("txz", "application/x-xz"),
      Known ("cab", "application/vnd.ms-cab-compressed"),
      Known ("jar", "application/java-archive"),
      Known ("lz", "application/x-lzip"),
      Known ("lzma", "application/x-lzma"),
      Known ("rtf", "application/rtf"),
      Known ("pages", "application/vnd.apple.pages"),
      Known ("numbers", "application/vnd.apple.numbers"),
      Known ("tsv", "text/tab-separated-values"),
      Known ("ada", "text/x-ada"),
      Known ("f", "text/x-fortran"),
      Known ("f90", "text/x-fortran"),
      Known ("f95", "text/x-fortran"),
      Known ("f03", "text/x-fortran"),
      Known ("f08", "text/x-fortran"),
      Known ("pas", "text/x-pascal"),
      Known ("r", "text/x-r"),
      Known ("scala", "text/x-scala"),
      Known ("dart", "text/x-dart"),
      Known ("asm", "text/x-asm"),
      Known ("s", "text/x-asm"),
      Known ("diff", "text/x-diff"),
      Known ("patch", "text/x-diff"),
      Known ("hs", "text/x-haskell"),
      Known ("jl", "text/x-julia"),
      Known ("groovy", "text/x-groovy"),
      Known ("gradle", "text/x-groovy"),
      Known ("cmake", "text/x-cmake"),
      Known ("mk", "text/x-makefile"),
      Known ("proto", "text/x-protobuf"),
      Known ("graphql", "text/x-graphql"),
      Known ("tcl", "text/x-tcl"),
      Known ("ipynb", "application/x-ipynb+json"),
      Known ("tex", "text/x-tex"),
      Known ("bib", "text/x-tex"),
      Known ("rst", "text/x-rst"),
      Known ("iso", "application/x-iso9660-image"),
      Known ("img", "application/x-raw-disk-image"),
      Known ("dmg", "application/x-apple-diskimage"),
      Known ("vmdk", "application/x-vmdk"),
      Known ("vdi", "application/x-virtualbox-vdi"),
      Known ("vhdx", "application/x-vhdx"),
      Known ("qcow2", "application/x-qemu-disk"),
      Known ("sqlite", "application/x-sqlite3"),
      Known ("sqlite3", "application/x-sqlite3"),
      Known ("db3", "application/x-sqlite3"),
      Known ("db", "application/x-database"),
      Known ("mdb", "application/x-msaccess"),
      Known ("accdb", "application/x-msaccess"),
      Known ("dbf", "application/x-dbf"),
      Known ("pem", "application/x-pem-file"),
      Known ("crt", "application/x-x509-ca-cert"),
      Known ("cer", "application/x-x509-ca-cert"),
      Known ("der", "application/x-x509-ca-cert"),
      Known ("csr", "application/pkcs10"),
      Known ("p12", "application/x-pkcs12"),
      Known ("pfx", "application/x-pkcs12"),
      Known ("gpg", "application/pgp-encrypted"),
      Known ("asc", "application/pgp-signature"),
      Known ("sig", "application/pgp-signature"),
      Known ("ics", "text/calendar"),
      Known ("vcf", "text/vcard"),
      Known ("srt", "application/x-subrip"),
      Known ("vtt", "text/vtt"),
      Known ("ass", "text/x-ssa"),
      Known ("ssa", "text/x-ssa"),
      Known ("so", "application/x-sharedlib"),
      Known ("dll", "application/x-sharedlib"),
      Known ("dylib", "application/x-sharedlib"),
      Known ("a", "application/x-archive"),
      Known ("lib", "application/x-archive"),
      Known ("o", "application/x-object"),
      Known ("dwg", "application/acad"),
      Known ("dxf", "application/dxf"),
      Known ("markdown", "text/markdown"),
      Known ("exe", "application/x-msdownload"),
      Known ("com", "application/x-msdos-program"),
      Known ("run", "application/x-run"),
      Known ("bin", "application/x-binary"),
      Known ("desktop", "application/x-desktop"),
      Known ("lnk", "application/x-ms-shortcut"),
      Known ("url", "application/x-mswinurl"),
      Known ("gguf", Gguf_Model),
      Known ("ggml", Ggml_Model),
      Known ("imatrix", "application/x-imatrix"),
      Known ("safetensors", Safetensors_Model),
      Known ("pt", Pytorch_Model),
      Known ("pth", Pytorch_Model),
      Known ("ckpt", "application/x-checkpoint"),
      Known ("onnx", "application/x-onnx"),
      Known ("ort", "application/x-onnx"),
      Known ("tflite", "application/x-tflite"),
      Known ("keras", "application/x-keras"),
      Known ("mlmodel", "application/x-coreml"),
      Known ("llamafile", "application/x-llamafile"),
      Known ("h5", "application/x-hdf5"),
      Known ("hdf5", "application/x-hdf5"),
      Known ("npy", "application/x-npy"),
      Known ("npz", "application/x-npz"),
      Known ("pkl", "application/x-pickle"),
      Known ("pickle", "application/x-pickle"),
      Known ("parquet", "application/x-parquet"),
      Known ("arrow", "application/x-arrow"),
      Known ("feather", "application/x-arrow")];

   function Filetype_For_Extension
     (Mapping   : String_Maps.Map;
      Extension : String)
      return String
   is
      Normal   : constant String := Normalize_Extension (Extension);
      Position : constant String_Maps.Cursor := Mapping.Find (Normal);
   begin
      if String_Maps.Has_Element (Position) then
         return String_Maps.Element (Position);
      end if;
      for Known of Further_Extensions loop
         if Ada.Strings.Unbounded.To_String (Known.Extension) = Normal then
            return Ada.Strings.Unbounded.To_String (Known.Filetype);
         end if;
      end loop;
      return "";
   end Filetype_For_Extension;

   function Icon_For_Filetype
     (Mapping  : String_Maps.Map;
      Filetype : String)
      return String
   is
      Position : constant String_Maps.Cursor := Mapping.Find (Files.Text_Basics.Trim_Blanks (Filetype));
   begin
      return (if String_Maps.Has_Element (Position) then String_Maps.Element (Position) else "");
   end Icon_For_Filetype;

   function Default_Classification return Classification is
      Result : Classification;

      procedure Extension (Name, Filetype : String) is
      begin
         Result.Extension_Filetypes.Include (Normalize_Extension (Name), Filetype);
      end Extension;

      procedure Icon (Filetype, Icon_Id : String) is
      begin
         Result.Icon_Mappings.Include (Filetype, Icon_Id);
      end Icon;

      Word_Document : constant String := "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
      Spreadsheet   : constant String := "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
   begin
      Extension ("txt", "text/plain");
      Extension ("adb", "text/x-ada");
      Extension ("ads", "text/x-ada");
      Extension ("md", "text/markdown");
      Extension ("json", "application/json");
      Extension ("xml", "application/xml");
      Extension ("png", "image/png");
      Extension ("jpg", "image/jpeg");
      Extension ("jpeg", "image/jpeg");
      Extension ("svg", "image/svg+xml");
      Extension ("svgz", "image/svg+xml");
      Extension ("pdf", "application/pdf");
      Extension ("zip", "application/zip");
      Extension ("docx", Word_Document);
      Extension ("xlsx", Spreadsheet);
      Extension ("tar", "application/x-tar");
      Extension ("tar.gz", "application/gzip-tar");
      Extension ("gz", "application/gzip");
      Extension ("mp3", "audio/mpeg");
      Extension ("wav", "audio/wav");
      Extension ("mp4", "video/mp4");

      Icon ("inode/directory", "folder");
      Icon ("inode/symlink", "link");
      Icon ("application/x-executable", "executable");
      Icon ("text/plain", "text");
      Icon ("text/x-ada", "ada");
      Icon ("text/markdown", "text");
      Icon ("application/json", "settings");
      Icon ("application/xml", "settings");
      Icon ("image/png", "image");
      Icon ("image/jpeg", "image");
      Icon ("image/svg+xml", "svg");
      Icon ("application/pdf", "pdf");
      Icon ("application/zip", "archive");
      Icon (Word_Document, "document");
      Icon (Spreadsheet, "spreadsheet");
      Icon ("application/x-tar", "archive");
      Icon ("application/gzip-tar", "archive");
      Icon ("application/gzip", "archive");
      Icon ("audio/mpeg", "audio");
      Icon ("audio/wav", "audio");
      Icon ("video/mp4", "video");
      Icon ("application/octet-stream", "unknown");
      return Result;
   end Default_Classification;

   function Normalized_Extension_Of
     (Name     : String;
      Dotfiles : Boolean := False)
      return String
   is
      Clean : constant String := Leaf_Name (Name);
      --  Files.Name_Parts' one rule for where an extension starts.
      Dot   : constant Natural := Files.Name_Parts.Extension_Start (Clean);
   begin
      if Dot /= 0 then
         return Normalize_Extension (Clean (Dot + 1 .. Clean'Last));
      elsif Dotfiles
        and then Clean'Length > 1
        and then Clean (Clean'First) = '.'
        and then Ada.Strings.Fixed.Index (Clean (Clean'First + 1 .. Clean'Last), ".") = 0
      then
         --  ".gitignore": its only dot leads, which the rule counts as name.
         return Normalize_Extension (Clean (Clean'First + 1 .. Clean'Last));
      end if;
      return "";
   end Normalized_Extension_Of;

   function Filetype_For_Name
     (Extensions : String_Maps.Map;
      Name       : String)
      return String
   is
      Clean : constant String := Leaf_Name (Name);
   begin
      --  Every dot that could start an extension under Files.Name_Parts'
      --  rule (May_Start_Extension), the first one first, so
      --  "archive.tar.gz" is tar.gz before gz.
      for Index in Clean'Range loop
         if Clean (Index) = '.' and then Files.Name_Parts.May_Start_Extension (Clean, Index) then
            declare
               Candidate : constant String :=
                 Normalize_Extension (Clean (Index + 1 .. Clean'Last));
               Mapped    : constant String :=
                 Filetype_For_Extension (Extensions, Candidate);
            begin
               if Mapped /= "" then
                  return Mapped;
               end if;
            end;
         end if;
      end loop;

      return "";
   end Filetype_For_Name;

   function Is_Extractable_Archive (Name : String) return Boolean is
     (Normalized_Extension_Of (Name) in "zip" | "7z" | "zst" | "tzst");

   --  Is_Presumed_Text by the extension map alone.
   function Presumed_By
     (Extensions : String_Maps.Map;
      Kind       : Files.Types.Item_Kind;
      Name       : String)
      return Boolean is
     (Kind in Files.Types.Regular_File_Item
      and then Leaf_Name (Name) /= ""
      and then Normalized_Extension_Of (Name) = ""
      and then Filetype_For_Name (Extensions, Name) = "");

   function Is_Presumed_Text
     (Classes : Classification;
      Kind    : Files.Types.Item_Kind;
      Name    : String)
      return Boolean is (Presumed_By (Classes.Extension_Filetypes, Kind, Name));

   Keynote_Type : constant String := "application/vnd.apple.keynote";
   Security_Key : constant String := "application/x-pem-file";

   function Is_Ambiguous
     (Classes : Classification;
      Kind    : Files.Types.Item_Kind;
      Name    : String)
      return Boolean is
     (Kind in Files.Types.Regular_File_Item
      and then
        ((Normalized_Extension_Of (Name) = "ts"
          and then Filetype_For_Name (Classes.Extension_Filetypes, Name) = "text/x-typescript")
         or else (Normalized_Extension_Of (Name) = "pth"
                  and then Filetype_For_Name (Classes.Extension_Filetypes, Name) = Pytorch_Model)
         or else (Normalized_Extension_Of (Name) = "bin"
                  and then Filetype_For_Name (Classes.Extension_Filetypes, Name) = "application/x-binary")
         or else (Normalized_Extension_Of (Name) = "key"
                  and then Filetype_For_Name (Classes.Extension_Filetypes, Name) = "")));

   function Told_Filetype (Name, Content : String) return String is
     (if Normalized_Extension_Of (Name) = "ts"
      then (if Content = Transport_Stream then Content else "")
      elsif Normalized_Extension_Of (Name) = "key" and then Content /= ""
      then (if Content = "application/zip" then Keynote_Type else Security_Key)
      elsif Normalized_Extension_Of (Name) = "pth"
      then (if Content = "text/plain" then Content else "")
      elsif Normalized_Extension_Of (Name) = "bin"
      then (if Content in Gguf_Model | Ggml_Model | Safetensors_Model | Pytorch_Model then Content else "")
      else "");

   function Was_Told (Name, Filetype : String) return Boolean is
     (if Normalized_Extension_Of (Name) = "ts" then Filetype = Transport_Stream
      elsif Normalized_Extension_Of (Name) = "pth" then Filetype = "text/plain"
      elsif Normalized_Extension_Of (Name) = "bin"
      then Filetype in Gguf_Model | Ggml_Model | Safetensors_Model | Pytorch_Model
      else Normalized_Extension_Of (Name) = "key" and then Filetype in Keynote_Type | Security_Key);

   --  Detect_Filetype by the extension map alone.
   function Filetype_By
     (Extensions : String_Maps.Map;
      Kind       : Files.Types.Item_Kind;
      Name       : String)
      return String
   is
   begin
      case Kind is
         when Files.Types.Directory_Item =>
            return "inode/directory";
         when Files.Types.Symlink_Item =>
            return "inode/symlink";
         when Files.Types.Executable_Item =>
            return "application/x-executable";
         when others =>
            declare
               Mapped : constant String := Filetype_For_Name (Extensions, Name);
            begin
               if Mapped /= "" then
                  return Mapped;
               elsif Presumed_By (Extensions, Kind, Name) then
                  --  A name that says nothing is a text's, as notes and
                  --  settings files are named; a listing asks the file itself
                  --  (File_System.Content_Info.Content_Filetype).
                  return "text/plain";
               end if;
            end;
      end case;

      return "application/octet-stream";
   end Filetype_By;

   function Detect_Filetype
     (Classes : Classification;
      Kind    : Files.Types.Item_Kind;
      Name    : String)
      return String is (Filetype_By (Classes.Extension_Filetypes, Kind, Name));

   --  Icon_Id_For by the icon map alone.
   function Icon_By
     (Icons    : String_Maps.Map;
      Kind     : Files.Types.Item_Kind;
      Filetype : String)
      return String
   is
      Mapped : constant String := Icon_For_Filetype (Icons, Filetype);
   begin
      if Mapped /= "" then
         return Mapped;
      end if;

      case Kind is
         when Files.Types.Directory_Item =>
            return "folder";
         when Files.Types.Symlink_Item =>
            return "link";
         when Files.Types.Executable_Item =>
            return "executable";
         when others =>
            return "unknown";
      end case;
   end Icon_By;

   function Icon_Id_For
     (Classes  : Classification;
      Kind     : Files.Types.Item_Kind;
      Filetype : String)
      return String is (Icon_By (Classes.Icon_Mappings, Kind, Filetype));

   function Icon_Name (Icon : Icon_Kind) return String is
   begin
      case Icon is
         when Folder_Icon     => return "folder";
         when Empty_Folder_Icon => return "folder-empty";
         when Link_Icon       => return "link";
         when Executable_Icon => return "executable";
         when Text_Icon       => return "text";
         when Markdown_Icon   => return "markdown";
         when Ada_Icon        => return "ada";
         when Image_Icon      => return "image";
         when Archive_Icon    => return "archive";
         when Audio_Icon      => return "audio";
         when Video_Icon      => return "video";
         when Pdf_Icon        => return "pdf";
         when Document_Icon   => return "document";
         when Spreadsheet_Icon => return "spreadsheet";
         when Code_Icon => return "code";
         when Package_Icon => return "package";
         when Email_Icon => return "email";
         when Presentation_Icon => return "presentation";
         when Settings_Icon => return "settings";
         when Ebook_Icon => return "ebook";
         when Font_Icon => return "font";
         when Model_Icon => return "model";
         when Ai_Model_Icon => return "ai-model";
         when Html_Icon => return "html";
         when Css_Icon => return "css";
         when Svg_Icon => return "svg";
         when Disk_Image_Icon => return "disk-image";
         when Database_Icon => return "database";
         when Certificate_Icon => return "certificate";
         when Calendar_Icon => return "calendar";
         when Contact_Icon => return "contact";
         when Subtitles_Icon => return "subtitles";
         when Library_Icon => return "library";
         when Drawing_Icon => return "drawing";
         when Unknown_Icon    => return "unknown";
      end case;
   end Icon_Name;

   function Label_Key (Label : Kind_Label) return String is
   begin
      case Label is
         when Extension_Label     => return "";
         when Text_Label          => return "info.kind.text";
         when Markdown_Label      => return "info.kind.markdown";
         when Ada_Source_Label    => return "info.kind.source.ada";
         when Json_Source_Label   => return "info.kind.source.json";
         when Xml_Source_Label    => return "info.kind.source.xml";
         when Png_Image_Label     => return "info.kind.image.png";
         when Jpeg_Image_Label    => return "info.kind.image.jpeg";
         when Pdf_Document_Label  => return "info.kind.document.pdf";
         when Word_Document_Label => return "info.kind.document.word";
         when Spreadsheet_Label   => return "info.kind.document.spreadsheet";
         when Archive_Label       => return "info.kind.archive";
         when Audio_Label         => return "info.kind.audio";
         when Video_Label         => return "info.kind.video";
      end case;
   end Label_Key;

   function Extra_Key (Extra : Extra_Fallback) return String is
   begin
      case Extra is
         when Extension_Extra => return "";
         when Text_Extra      => return "info.extra.text";
         when Markdown_Extra  => return "info.extra.markdown";
         when Image_Extra     => return "info.extra.image";
      end case;
   end Extra_Key;

   --  The one MIME table. Exact entries win over the family (prefix) entries;
   --  a filetype in neither is labelled by its extension and shows the
   --  unknown icon. Matching is case-sensitive, as filetypes are stored.
   type Mime_Rule is record
      Mime  : Files.Types.UString;
      Facts : Filetype_Facts;
   end record;

   type Mime_Rules is array (Positive range <>) of Mime_Rule;

   function "+" (Text : String) return Files.Types.UString
     renames Ada.Strings.Unbounded.To_Unbounded_String;

   Exact_Rules : constant Mime_Rules :=
     [(+"text/plain", (Text_Label, Text_Extra, Text_Icon)),
      (+"text/markdown", (Markdown_Label, Markdown_Extra, Markdown_Icon)),
      (+"text/x-ada", (Ada_Source_Label, Extension_Extra, Text_Icon)),
      (+"application/json", (Json_Source_Label, Extension_Extra, Settings_Icon)),
      (+"application/xml", (Xml_Source_Label, Extension_Extra, Settings_Icon)),
      (+"image/png", (Png_Image_Label, Image_Extra, Image_Icon)),
      (+"image/jpeg", (Jpeg_Image_Label, Image_Extra, Image_Icon)),
      (+"image/svg+xml", (Extension_Label, Image_Extra, Svg_Icon)),
      (+"application/pdf", (Pdf_Document_Label, Extension_Extra, Pdf_Icon)),
      (+"application/vnd.openxmlformats-officedocument.wordprocessingml.document",
       (Word_Document_Label, Extension_Extra, Document_Icon)),
      (+"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
       (Spreadsheet_Label, Extension_Extra, Spreadsheet_Icon)),
      (+"application/zip", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"application/x-tar", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"application/gzip-tar", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"application/gzip", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"audio/mpeg", (Audio_Label, Extension_Extra, Audio_Icon)),
      (+"audio/wav", (Audio_Label, Extension_Extra, Audio_Icon)),
      (+"video/mp4", (Video_Label, Extension_Extra, Video_Icon)),
      (+"application/msword", (Word_Document_Label, Extension_Extra, Document_Icon)),
      (+"application/vnd.oasis.opendocument.text", (Extension_Label, Extension_Extra, Document_Icon)),
      (+"application/vnd.ms-excel", (Spreadsheet_Label, Extension_Extra, Spreadsheet_Icon)),
      (+"application/vnd.oasis.opendocument.spreadsheet", (Spreadsheet_Label, Extension_Extra, Spreadsheet_Icon)),
      (+"text/csv", (Extension_Label, Extension_Extra, Spreadsheet_Icon)),
      (+"text/html", (Extension_Label, Extension_Extra, Html_Icon)),
      (+"application/xhtml+xml", (Extension_Label, Extension_Extra, Html_Icon)),
      (+"text/css", (Extension_Label, Extension_Extra, Css_Icon)),
      (+"text/x-scss", (Extension_Label, Extension_Extra, Css_Icon)),
      (+"text/x-sass", (Extension_Label, Extension_Extra, Css_Icon)),
      (+"text/x-less", (Extension_Label, Extension_Extra, Css_Icon)),
      (+"text/x-vue", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-svelte", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/javascript", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-python", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-c", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-c++", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-java", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-rust", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-go", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-typescript", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-ruby", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-php", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-lua", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-perl", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-swift", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-kotlin", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-csharp", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-sql", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-shellscript", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-batch", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-powershell", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-gpr", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-toml", (Extension_Label, Extension_Extra, Settings_Icon)),
      (+"text/yaml", (Extension_Label, Extension_Extra, Settings_Icon)),
      (+"text/x-ini", (Extension_Label, Extension_Extra, Settings_Icon)),
      (+"application/vnd.debian.binary-package", (Extension_Label, Extension_Extra, Package_Icon)),
      (+"application/x-rpm", (Extension_Label, Extension_Extra, Package_Icon)),
      (+"application/vnd.appimage", (Extension_Label, Extension_Extra, Package_Icon)),
      (+"application/vnd.flatpak", (Extension_Label, Extension_Extra, Package_Icon)),
      (+"application/vnd.snap", (Extension_Label, Extension_Extra, Package_Icon)),
      (+"application/vnd.android.package-archive", (Extension_Label, Extension_Extra, Package_Icon)),
      (+"application/x-msi", (Extension_Label, Extension_Extra, Package_Icon)),
      (+"message/rfc822", (Extension_Label, Extension_Extra, Email_Icon)),
      (+"application/vnd.ms-outlook", (Extension_Label, Extension_Extra, Email_Icon)),
      (+"application/mbox", (Extension_Label, Extension_Extra, Email_Icon)),
      (+"application/vnd.oasis.opendocument.presentation", (Extension_Label, Extension_Extra, Presentation_Icon)),
      (+"application/vnd.openxmlformats-officedocument.presentationml.presentation",
       (Extension_Label, Extension_Extra, Presentation_Icon)),
      (+"application/vnd.apple.keynote", (Extension_Label, Extension_Extra, Presentation_Icon)),
      (+"application/vnd.ms-powerpoint", (Extension_Label, Extension_Extra, Presentation_Icon)),
      (+"application/epub+zip", (Extension_Label, Extension_Extra, Ebook_Icon)),
      (+"application/x-mobipocket-ebook", (Extension_Label, Extension_Extra, Ebook_Icon)),
      (+"application/vnd.amazon.ebook", (Extension_Label, Extension_Extra, Ebook_Icon)),
      (+"application/vnd.comicbook+zip", (Extension_Label, Extension_Extra, Ebook_Icon)),
      (+"application/vnd.comicbook-rar", (Extension_Label, Extension_Extra, Ebook_Icon)),
      (+"application/x-cb7", (Extension_Label, Extension_Extra, Ebook_Icon)),
      (+"application/x-blender", (Extension_Label, Extension_Extra, Model_Icon)),
      (+"application/x-freecad", (Extension_Label, Extension_Extra, Model_Icon)),
      (+Gguf_Model, (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+Ggml_Model, (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"application/x-imatrix", (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+Safetensors_Model, (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+Pytorch_Model, (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"application/x-checkpoint", (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"application/x-onnx", (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"application/x-tflite", (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"application/x-keras", (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"application/x-coreml", (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"application/x-llamafile", (Extension_Label, Extension_Extra, Ai_Model_Icon)),
      (+"text/x-fortran", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-pascal", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-r", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-scala", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-dart", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-asm", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-diff", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-haskell", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-julia", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-groovy", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-cmake", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-makefile", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-protobuf", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-graphql", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/x-tcl", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"application/x-ipynb+json", (Extension_Label, Extension_Extra, Code_Icon)),
      (+"text/tab-separated-values", (Extension_Label, Extension_Extra, Spreadsheet_Icon)),
      (+"application/rtf", (Extension_Label, Extension_Extra, Document_Icon)),
      (+"application/vnd.apple.pages", (Extension_Label, Extension_Extra, Document_Icon)),
      (+"application/vnd.apple.numbers", (Spreadsheet_Label, Extension_Extra, Spreadsheet_Icon)),
      (+"application/vnd.ms-cab-compressed", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"application/java-archive", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"application/x-lzip", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"application/x-lzma", (Archive_Label, Extension_Extra, Archive_Icon)),
      (+"application/x-iso9660-image", (Extension_Label, Extension_Extra, Disk_Image_Icon)),
      (+"application/x-raw-disk-image", (Extension_Label, Extension_Extra, Disk_Image_Icon)),
      (+"application/x-apple-diskimage", (Extension_Label, Extension_Extra, Disk_Image_Icon)),
      (+"application/x-vmdk", (Extension_Label, Extension_Extra, Disk_Image_Icon)),
      (+"application/x-virtualbox-vdi", (Extension_Label, Extension_Extra, Disk_Image_Icon)),
      (+"application/x-vhdx", (Extension_Label, Extension_Extra, Disk_Image_Icon)),
      (+"application/x-qemu-disk", (Extension_Label, Extension_Extra, Disk_Image_Icon)),
      (+"application/x-sqlite3", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-database", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-msaccess", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-dbf", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-hdf5", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-npy", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-npz", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-pickle", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-parquet", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-arrow", (Extension_Label, Extension_Extra, Database_Icon)),
      (+"application/x-pem-file", (Extension_Label, Extension_Extra, Certificate_Icon)),
      (+"application/x-x509-ca-cert", (Extension_Label, Extension_Extra, Certificate_Icon)),
      (+"application/pkcs10", (Extension_Label, Extension_Extra, Certificate_Icon)),
      (+"application/x-pkcs12", (Extension_Label, Extension_Extra, Certificate_Icon)),
      (+"application/pgp-encrypted", (Extension_Label, Extension_Extra, Certificate_Icon)),
      (+"application/pgp-signature", (Extension_Label, Extension_Extra, Certificate_Icon)),
      (+"text/calendar", (Extension_Label, Extension_Extra, Calendar_Icon)),
      (+"text/vcard", (Extension_Label, Extension_Extra, Contact_Icon)),
      (+"application/x-subrip", (Extension_Label, Extension_Extra, Subtitles_Icon)),
      (+"text/vtt", (Extension_Label, Extension_Extra, Subtitles_Icon)),
      (+"text/x-ssa", (Extension_Label, Extension_Extra, Subtitles_Icon)),
      (+"application/x-sharedlib", (Extension_Label, Extension_Extra, Library_Icon)),
      (+"application/x-archive", (Extension_Label, Extension_Extra, Library_Icon)),
      (+"application/x-object", (Extension_Label, Extension_Extra, Library_Icon)),
      (+"application/acad", (Extension_Label, Extension_Extra, Drawing_Icon)),
      (+"application/dxf", (Extension_Label, Extension_Extra, Drawing_Icon)),
      (+"application/x-msdownload", (Extension_Label, Extension_Extra, Executable_Icon)),
      (+"application/x-msdos-program", (Extension_Label, Extension_Extra, Executable_Icon)),
      (+"application/x-run", (Extension_Label, Extension_Extra, Executable_Icon)),
      (+"application/x-binary", (Extension_Label, Extension_Extra, Executable_Icon)),
      (+"application/x-desktop", (Extension_Label, Extension_Extra, Link_Icon)),
      (+"application/x-ms-shortcut", (Extension_Label, Extension_Extra, Link_Icon)),
      (+"application/x-mswinurl", (Extension_Label, Extension_Extra, Link_Icon)),
      (+"application/octet-stream", (Extension_Label, Extension_Extra, Unknown_Icon))];

   Family_Rules : constant Mime_Rules :=
     [(+"image/", (Extension_Label, Image_Extra, Image_Icon)),
      (+"font/", (Extension_Label, Extension_Extra, Font_Icon)),
      (+"model/", (Extension_Label, Extension_Extra, Model_Icon)),
      (+"text/", (Extension_Label, Extension_Extra, Text_Icon))];

   function Filter_Type_Of (Is_Folder : Boolean; Filetype : String) return Files.Filter_Terms.Item_Type is
     (if Is_Folder then Files.Filter_Terms.Folder_Type
      else
        (case Family_Of (Filetype) is
            when Image_Family => Files.Filter_Terms.Image_Type,
            when Audio_Family => Files.Filter_Terms.Audio_Type,
            when Video_Family => Files.Filter_Terms.Video_Type,
            when Document_Family => Files.Filter_Terms.Document_Type,
            when Archive_Family => Files.Filter_Terms.Archive_Type,
            when Other_Family => Files.Filter_Terms.File_Type));

   function Family_Of (Filetype : String) return Filetype_Family is
      use Files.Text_Basics;
      Mime : constant String := Files.Text_Case.To_Lower_Ascii (Filetype);
   begin
      if Starts_With (Mime, "image/") then
         return Image_Family;
      elsif Starts_With (Mime, "audio/") then
         return Audio_Family;
      elsif Starts_With (Mime, "video/") then
         return Video_Family;
      --  Software of the vendors' own types is no document.
      elsif (for some Rule of Exact_Rules =>
               Rule.Facts.Icon = Package_Icon and then Ada.Strings.Unbounded.To_String (Rule.Mime) = Mime)
      then
         return Other_Family;
      elsif (for some Rule of Exact_Rules =>
               Rule.Facts.Icon = Archive_Icon and then Ada.Strings.Unbounded.To_String (Rule.Mime) = Mime)
      then
         return Archive_Family;
      elsif Starts_With (Mime, "text/")
        or else Mime = "application/pdf"
        or else Starts_With (Mime, "application/json")
        or else Starts_With (Mime, "application/xml")
        or else Mime in "application/xhtml+xml" | "application/rtf"
        or else Starts_With (Mime, "application/vnd.")
      then
         return Document_Family;
      elsif Starts_With (Mime, "application/x-tar")
        or else Starts_With (Mime, "application/gzip")
        or else Starts_With (Mime, "application/x-7z")
        or else Starts_With (Mime, "application/x-rar")
        or else Mime = "application/x-xz"
        or else Mime = "application/x-bzip2"
        or else Mime = "application/zstd"
      then
         return Archive_Family;
      else
         return Other_Family;
      end if;
   end Family_Of;

   function Facts_For (Filetype : String) return Filetype_Facts is
      use type Files.Types.UString;
   begin
      for Rule of Exact_Rules loop
         if Rule.Mime = Filetype then
            return Rule.Facts;
         end if;
      end loop;

      for Rule of Family_Rules loop
         if Files.Text_Basics.Starts_With (Filetype, Ada.Strings.Unbounded.To_String (Rule.Mime)) then
            return Rule.Facts;
         end if;
      end loop;

      --  A file the type bands put among the archives, audio or video is
      --  labelled so too.
      case Family_Of (Filetype) is
         when Archive_Family =>
            return (Archive_Label, Extension_Extra, Archive_Icon);
         when Audio_Family =>
            return (Audio_Label, Extension_Extra, Audio_Icon);
         when Video_Family =>
            return (Video_Label, Extension_Extra, Video_Icon);
         when Image_Family | Document_Family | Other_Family =>
            return (others => <>);
      end case;
   end Facts_For;

   function Resolve_Icon
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Icon_Id  : String)
      return Icon_Kind
   is
      Own : constant Icon_Kind := Facts_For (Filetype).Icon;
   begin
      for Icon in Icon_Kind loop
         if Icon_Name (Icon) = Icon_Id then
            --  "unknown" says only that this is a file -- it is also what a
            --  filetype the settings do not map is given -- so a filetype
            --  with an icon of its own is drawn with that. "text" says a
            --  person can read it, and a settings file written before
            --  archives, sound, film, source, settings and the like had icons
            --  maps some of them so: it yields to those icons only. "image"
            --  is what such a file gives a drawing of shapes.
            if Kind in Files.Types.Regular_File_Item | Files.Types.Other_Item | Files.Types.Unknown_Item
              and then
                ((Icon = Unknown_Icon and then Own /= Unknown_Icon)
                 or else (Icon = Text_Icon and then Own in Archive_Icon .. Drawing_Icon)
                 or else (Icon = Image_Icon and then Own = Svg_Icon))
            then
               return Own;
            end if;
            return Icon;
         end if;
      end loop;

      case Kind is
         when Files.Types.Directory_Item =>
            return Folder_Icon;
         when Files.Types.Executable_Item =>
            return Executable_Icon;
         when Files.Types.Symlink_Item =>
            return Link_Icon;
         when Files.Types.Regular_File_Item | Files.Types.Other_Item | Files.Types.Unknown_Item =>
            return Facts_For (Filetype).Icon;
      end case;
   end Resolve_Icon;

end Files.File_Types;

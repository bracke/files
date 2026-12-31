with Files.Text_Basics;
with Files.Text_Case;

separate (Files.File_System.Thumbnails)
function Is_Text_Item
  (Kind     : Files.Types.Item_Kind;
   Filetype : String;
   Name     : String)
   return Boolean
is
   Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
   Lower     : constant String := Files.Text_Case.To_Lower_Ascii (Name);
begin
   if Kind = Files.Types.Directory_Item or else Kind = Files.Types.Symlink_Item then
      return False;
   end if;
   return Files.Text_Basics.Starts_With (Files.Text_Case.To_Lower_Ascii (Filetype), "text/")
     or else Extension in
       "txt" | "text" | "md" | "markdown" | "rst" | "adoc" | "org" | "log" | "csv" | "tsv"
       | "json" | "jsonc" | "yaml" | "yml" | "toml" | "ini" | "cfg" | "conf" | "properties" | "env"
       | "xml" | "html" | "htm" | "xhtml" | "css" | "scss" | "sass" | "less" | "js" | "mjs" | "ts"
       | "tsx" | "jsx" | "vue" | "svelte"
       | "py" | "rb" | "pl" | "pm" | "php" | "lua" | "r" | "jl" | "sh" | "bash" | "zsh" | "fish"
       | "ps1" | "bat" | "cmd" | "c" | "h" | "cc" | "cpp" | "cxx" | "hpp" | "hh" | "cs" | "java"
       | "kt" | "kts" | "scala" | "go" | "rs" | "swift" | "m" | "mm" | "zig" | "nim" | "hs" | "ml"
       | "ex" | "exs" | "erl" | "clj" | "lisp" | "el" | "scm" | "dart" | "groovy" | "gradle"
       | "ada" | "adb" | "ads" | "gpr" | "pas" | "f90" | "sql" | "tex" | "bib" | "cmake" | "mk"
       | "diff" | "patch" | "srt" | "vtt" | "desktop" | "service" | "gitignore" | "editorconfig"
       | "catalog"
     or else Lower in
       "makefile" | "gnumakefile" | "dockerfile" | "readme" | "license" | "copying" | "authors"
       | "changelog" | "news" | "todo" | "install"
     --  LICENSE-MIT, README.de, COPYING.LIB and the like.
     or else (Extension = ""
              and then (Files.Text_Basics.Starts_With (Lower, "license")
                        or else Files.Text_Basics.Starts_With (Lower, "readme")
                        or else Files.Text_Basics.Starts_With (Lower, "copying")));
end Is_Text_Item;

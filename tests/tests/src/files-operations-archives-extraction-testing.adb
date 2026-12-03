package body Files.Operations.Archives.Extraction.Testing is

   function Names_Are_Extractable
     (Entries          : Zlib.Archive_Entry_Array;
      Dos_Rules        : Boolean;
      Case_Insensitive : Boolean) return Boolean is
     (Files.Operations.Archives.Extraction.First_Unextractable (Entries, Dos_Rules, Case_Insensitive) = "");

   function First_Unextractable
     (Entries          : Zlib.Archive_Entry_Array;
      Dos_Rules        : Boolean;
      Case_Insensitive : Boolean) return String renames Files.Operations.Archives.Extraction.First_Unextractable;

end Files.Operations.Archives.Extraction.Testing;

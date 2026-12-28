package body Files.Operations.Archives.Zstandard.Testing is

   function Stays_Below (Link_Name, Target : String) return Boolean
     renames Files.Operations.Archives.Zstandard.Stays_Below;

end Files.Operations.Archives.Zstandard.Testing;

package body Files.Operations.Archives.Tars.Testing is

   function Stays_Below (Link_Name, Target : String) return Boolean
     renames Files.Operations.Archives.Tars.Stays_Below;

end Files.Operations.Archives.Tars.Testing;

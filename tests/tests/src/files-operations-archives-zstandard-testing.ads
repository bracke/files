--  What the suite reaches of Files.Operations.Archives.Zstandard that is not part of its interface.
package Files.Operations.Archives.Zstandard.Testing is

   --  Whether a symbolic link named Link_Name, saying Target, leads to a
   --  place below the folder both are extracted into.
   --
   --  @param Link_Name The link's own path in the archive.
   --  @param Target What the link says.
   --  @return True when the link may be made.
   function Stays_Below (Link_Name, Target : String) return Boolean;

end Files.Operations.Archives.Zstandard.Testing;

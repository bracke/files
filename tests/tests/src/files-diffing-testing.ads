--  What the suite reaches of Files.Diffing that is not part of its interface.
package Files.Diffing.Testing is

   --  Write Text as the whole of a file, into the file itself.
   --
   --  @param Target The file, no link.
   --  @param Text What it is to hold.
   procedure Write_In_Place (Target : String; Text : String);

end Files.Diffing.Testing;

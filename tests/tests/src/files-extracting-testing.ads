--  What the suite reaches of Files.Extracting that is not part of its
--  interface: the work done here, by no run of its own.
package Files.Extracting.Testing is

   --  Make the work's folder and what Extract reads there, starting nothing.
   --
   --  @param Sources The files.
   --  @return The work's folder; "" when it could not be made.
   function Prepared (Sources : Source_List) return String;

   --  Extract the text here, with the character tables shipped.
   --
   --  @param Work The work's folder.
   procedure Extract (Work : String);

end Files.Extracting.Testing;

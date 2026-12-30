package body Files.Regexp_Builder.Testing is

   function Expression_Of (Item : Pattern) return String renames Files.Regexp_Builder.Expression_Of;

   function Read (Expression : String; Item : out Pattern) return Boolean renames Files.Regexp_Builder.Read;

end Files.Regexp_Builder.Testing;

--  What the suite reaches of Files.Regexp_Builder that is not part of its interface.
package Files.Regexp_Builder.Testing is

   --  @param Item The blocks.
   --  @return The expression that stands for them; a block with no text yet
   --    adds nothing to it. "" when none adds anything.
   function Expression_Of (Item : Pattern) return String;

   --  Read an expression as blocks.
   --
   --  @param Expression The expression.
   --  @param Item The blocks Expression_Of writes it from.
   --  @return False when no blocks write exactly this expression.
   function Read (Expression : String; Item : out Pattern) return Boolean;

end Files.Regexp_Builder.Testing;

with Project_Tools.Ada_Source.Tokens;
use Project_Tools.Ada_Source;

--  How check_all's guards read a source's structure from its tokens: where
--  a subprogram body or a program unit opens, where a statement ends, and
--  how many arguments a parenthesized group passes. One reading, so two
--  guards framing the same source frame it alike.
package Token_Structure is

   --  Whether the "procedure", "function" or "entry" at From begins a
   --  body: an "is" at its own depth before any ";" or "renames", and not
   --  "is new", "is separate", "is abstract", "is null", "is <>" or an
   --  expression function's "is (" or "is [". One in a parameter list (an
   --  access to a subprogram) ends at the ")" that closes the list.
   --  @param Toks Tokens to read.
   --  @param From The index of the "procedure", "function" or "entry".
   --  @return Whether a body follows.
   function Opens_Subprogram_Body (Toks : Tokens.Token_List; From : Positive) return Boolean;

   --  Whether the "package", "task" or "protected" at From begins a unit
   --  that "end" closes: an "is" before any ";" or "renames", and not "is
   --  separate" nor a package's "is new".
   --  @param Toks Tokens to read.
   --  @param From The index of the "package", "task" or "protected".
   --  @return Whether a unit "end" closes follows.
   function Opens_Program_Unit (Toks : Tokens.Token_List; From : Positive) return Boolean;

   --  The index of the ";" that ends the statement at From, at its own
   --  parenthesis depth.
   --  @param Toks Tokens to read.
   --  @param From The statement's first token.
   --  @return The ";", or past the end when none does.
   function Statement_End (Toks : Tokens.Token_List; From : Positive) return Positive;

   --  How many arguments the group opening at Open ("(" or "[") passes:
   --  its commas at its own depth, plus one.
   --  @param Toks Tokens to read.
   --  @param Open The index of the "(" or "[".
   --  @return The count of arguments.
   function Group_Arguments (Toks : Tokens.Token_List; Open : Positive) return Positive;

   --  Visit each argument the group opening at Open ("(" or "[") passes, in
   --  order: the tokens between the group's commas at its own depth, a
   --  nested group within an argument kept whole. A group the source leaves
   --  open ends with the tokens.
   --  @param Toks Tokens to read.
   --  @param Open The index of the "(" or "[".
   --  @param Visit Called with each argument's first and last token (First
   --  past Last for an empty one).
   procedure For_Each_Argument
     (Toks  : Tokens.Token_List;
      Open  : Positive;
      Visit : not null access procedure (First, Last : Natural));

end Token_Structure;

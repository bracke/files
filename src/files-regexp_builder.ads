with Ada.Containers.Indefinite_Holders;
with Ada.Containers.Vectors;

with Files.Types;

with Regexp;

--  A regular expression put together from blocks: what the regexp helper
--  works out from what is chosen in it, and the blocks an expression it can
--  write is read back as. Text alone.
package Files.Regexp_Builder is

   --  What a block stands for: the text as it is, digits, letters, what
   --  parts words in a file's name, a date, one of several words, or any
   --  characters at all.
   type Block_Kind is (Literal, Digit, Letter, Separator, Date, One_Of, Anything);

   --  How a date is written: 2026-12-31, 31.12.2026 or 20261231.
   type Date_Form is (Year_First, Day_First, Digits_Only);

   --  How often a block occurs.
   type Repeat is (Once, Maybe, Several, Any_Number, Twice, Three_Times, Four_Times);

   --  Which part of a name the blocks stand for.
   type Extent is (Anywhere, Whole, Beginning, Ending);

   --  One block.
   --
   --  @field Kind What it stands for.
   --  @field Text A Literal's text, or a One_Of's words, apart by commas.
   --  @field Form How a Date is written.
   --  @field Times How often it occurs.
   type Block is record
      Kind  : Block_Kind := Literal;
      Text  : Files.Types.UString;
      Form  : Date_Form := Year_First;
      Times : Repeat := Once;
   end record;

   package Block_Vectors is new Ada.Containers.Vectors (Positive, Block);

   --  How many blocks an expression may have.
   Max_Blocks : constant := 20;

   --  The blocks and where they stand.
   --
   --  @field Where Which part of a name they stand for.
   --  @field Blocks The blocks in their order.
   type Pattern is record
      Where  : Extent := Anywhere;
      Blocks : Block_Vectors.Vector;
   end record;

   --  What the regexp helper is at: the blocks, the expression, which may
   --  be typed too, and a text to try it on.
   --
   --  @field Blocks The blocks as they were last.
   --  @field As_Blocks Expression is what the blocks write; no blocks write
   --    one typed otherwise.
   --  @field Expression The expression.
   --  @field Sample The text it is tried on.
   type Draft is record
      Blocks     : Pattern;
      As_Blocks  : Boolean := True;
      Expression : Files.Types.UString;
      Sample     : Files.Types.UString;
   end record;

   --  What an expression is tried on while it is put together: the names in
   --  a folder, or the lines of an open text.
   --
   --  @field Are_Lines Whether they are lines.
   --  @field Texts The names or lines.
   type Samples is record
      Are_Lines : Boolean := False;
      Texts     : Files.Types.String_Vectors.Vector;
   end record;

   --  How many of them are worth handing over.
   Most_Samples : constant := 5_000;

   --  @param Item The draft.
   --  @param Expression The expression typed in it.
   --  @return The draft with it, and the blocks that write it.
   function With_Expression (Item : Draft; Expression : String) return Draft;

   --  @param Item The draft.
   --  @param Blocks The blocks put together in it.
   --  @return The draft with them, and the expression they write.
   function With_Blocks (Item : Draft; Blocks : Pattern) return Draft;

   --  A compiled expression is large: it is kept off the stack, which is
   --  small on Windows.
   package Expression_Holders is new Ada.Containers.Indefinite_Holders (Regexp.Regexp, Regexp."=");

   --  What became of an expression.
   --
   --  @field Status Whether it is right, or what is wrong with it.
   --  @field Error_Offset The byte at fault, from 1; 0 for none.
   --  @field Expression The expression when it is right, else empty.
   type Compilation is record
      Status       : Regexp.Compile_Status := Regexp.Empty_Pattern;
      Error_Offset : Natural := 0;
      Expression   : Expression_Holders.Holder;
   end record;

   --  Compile an expression as a filter and a search do.
   --
   --  @param Expression The expression.
   --  @return What became of it.
   function Compiled (Expression : String) return Compilation;

   --  What is said of an expression: the words' catalog key, and the
   --  character at fault, counted from 1; 0 when none is.
   --
   --  @field Key The catalog key.
   --  @field Position The character at fault, 0 for none.
   type Verdict is record
      Key      : Files.Types.UString;
      Position : Natural := 0;
   end record;

   --  @param Expression The expression.
   --  @param Result What Compiled made of it.
   --  @return What to say of it: that it is right, or what is wrong where.
   function Verdict_Of (Expression : String; Result : Compilation) return Verdict;

   --  Where a compiled expression matches first in a text.
   --
   --  @param Expression The expression, a right one.
   --  @param Text The text.
   --  @param First Offset of the first byte matched, from 1.
   --  @param Last Offset of the last; less than First for an empty match.
   --  @return False when it does not match.
   function Matches (Expression : Expression_Holders.Holder; Text : String; First, Last : out Natural) return Boolean;

private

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

end Files.Regexp_Builder;

--  A search of one text for what a filter asks of a file's contents, the
--  text handed over in pieces: a file as long as it likes is searched with
--  only a piece of it in memory. Text alone; the content search
--  (Files.File_System.Search) reads the files.
package Files.Filter_Terms.Contents is

   --  How far the search of one text has come.
   type Scan is private;

   --  @param Filter What is looked for. Its words with * or ? are a name's
   --    (Name_Allows_Contents) and not looked for here.
   --  @return A search that has seen no text.
   function Start (Filter : Terms) return Scan;

   --  Search the text's next piece. Every word may be in another piece, but
   --  each has to be within one: a piece is whole lines, or a page. A line
   --  too long to be held goes in several, each beginning with the end of
   --  the one before.
   --
   --  @param State The search.
   --  @param Text The piece, UTF-8.
   --  @param Page The page the piece is, 0 for lines, which are counted.
   procedure Add (State : in out Scan; Text : String; Page : Natural := 0);

   --  @param State The search.
   --  @return True when nothing in the rest of the text can change Matches.
   function Is_Decided (State : Scan) return Boolean;

   --  @param State The search, of the whole text or decided.
   --  @return True when the text has every word looked for, anywhere in it,
   --    and none excluded, and a line that matches the expression.
   function Matches (State : Scan) return Boolean;

   --  @param State The search, of the whole text.
   --  @return True when the text might match, but the expression took too
   --    long over a line of it to say.
   function Is_Unsure (State : Scan) return Boolean;

   --  @param State The search.
   --  @return The first place one of the words, or the expression, was found
   --    at; the default for none (only excluded words were asked for).
   function Place_Of (State : Scan) return Files.Types.Text_Place;

private

   package Flag_Vectors is new Ada.Containers.Vectors (Positive, Boolean);

   type Scan is record
      Filter        : Terms;
      --  Which of the filter's words were seen, one for each.
      Seen          : Flag_Vectors.Vector;
      Pattern_Seen  : Boolean := False;
      --  The expression took too long over one of the lines.
      Cut_Short     : Boolean := False;
      --  Line ends in the pieces so far.
      Lines         : Natural := 0;
      Place         : Files.Types.Text_Place;
   end record;

end Files.Filter_Terms.Contents;

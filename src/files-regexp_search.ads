with Ada.Real_Time;

with Guikit.Regexp_Builder;

--  Searching an open text for an expression, line by line, as Quick Look and
--  the compare window do. It runs on the window's thread, so a search that
--  takes too long is cut short rather than keep the window waiting.
package Files.Regexp_Search is

   --  One search, over as many lines as it is asked for.
   --
   --  @field Expression The expression; empty when it is not a right one,
   --    which finds nothing.
   --  @field Began When the search began.
   --  @field Cut_Short Not everything was searched.
   --  @field Is_Over It took too long, and finds no more.
   type Search is record
      Expression : Guikit.Regexp_Builder.Expression_Holders.Holder;
      Began      : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Cut_Short  : Boolean := False;
      Is_Over    : Boolean := False;
   end record;

   --  @param Expression The expression as it is typed.
   --  @return A search for it that begins now.
   function Started (Expression : String) return Search;

   --  The next place the expression matches, as Guikit.Text_Preview.Find asks
   --  for it: within one line of Content where that has several, whatever the
   --  case, and never an empty one.
   --
   --  @param Item The search.
   --  @param Content The text.
   --  @param From The byte to search from, counted from 1.
   --  @param First The first byte matched.
   --  @param Last The last; less than First when nothing more matches.
   procedure Next
     (Item    : in out Search;
      Content : String;
      From    : Positive;
      First   : out Positive;
      Last    : out Natural);

end Files.Regexp_Search;

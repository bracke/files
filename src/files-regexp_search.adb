with Regexp;

with Files.Timing;

package body Files.Regexp_Search is

   --  How long a search goes on.
   Most_Time : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (250);

   function Started (Expression : String) return Search is
     ((Expression => Guikit.Regexp_Builder.Compiled (Expression).Expression,
       Began      => Ada.Real_Time.Clock,
       others     => <>));

   procedure Next
     (Item    : in out Search;
      Content : String;
      From    : Positive;
      First   : out Positive;
      Last    : out Natural)
   is
      use type Regexp.Match_Status;

      --  Offset is of a byte in Content, from 1.
      function At_Offset (Offset : Positive) return Character is (Content (Content'First + Offset - 1));

      Line_First : Positive := From;
      Line_Last  : Natural;
      Start      : Positive := From;
      Found      : Regexp.Match_Result;
   begin
      First := 1;
      Last := 0;
      if Item.Expression.Is_Empty then
         return;
      end if;
      while Line_First > 1 and then Line_First - 1 <= Content'Length
        and then At_Offset (Line_First - 1) /= ASCII.LF
      loop
         Line_First := Line_First - 1;
      end loop;
      while Start <= Content'Length loop
         Line_Last := Start - 1;
         while Line_Last < Content'Length and then At_Offset (Line_Last + 1) /= ASCII.LF loop
            Line_Last := Line_Last + 1;
         end loop;
         while Start <= Line_Last loop
            if Item.Is_Over or else Files.Timing.Elapsed (Ada.Real_Time.Clock, Item.Began, Most_Time) then
               Item.Cut_Short := True;
               Item.Is_Over := True;
               return;
            end if;
            Found :=
              Regexp.Find_From
                (Item.Expression.Constant_Reference,
                 Content (Content'First + Line_First - 1 .. Content'First + Line_Last - 1),
                 Start - Line_First + 1,
                 (Character_Mode => Regexp.UTF_8_Mode, others => <>));
            if Found.Status = Regexp.Match_Limit_Exceeded then
               --  The rest of this line is left out, the others are not.
               Item.Cut_Short := True;
            end if;
            exit when Found.Status /= Regexp.Match_Ok;
            if Found.Last >= Found.First then
               First := Line_First + Found.First - 1;
               Last := Line_First + Found.Last - 1;
               return;
            end if;
            --  An empty match marks nothing: on to the next character.
            Start := Natural'Max (Start, Line_First + Found.First - 1) + 1;
            while Start <= Line_Last and then Character'Pos (At_Offset (Start)) in 16#80# .. 16#BF# loop
               Start := Start + 1;
            end loop;
         end loop;
         Line_First := Line_Last + 2;
         Start := Line_First;
      end loop;
   end Next;

end Files.Regexp_Search;

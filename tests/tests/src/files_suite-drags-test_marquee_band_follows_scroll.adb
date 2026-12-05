with Files.Rendering.Layouts;
separate (Files_Suite.Drags)
   --  The marquee's band, as the window moves it while it auto-scrolls: the
   --  origin stays on the row the press was on (its screen y moves up by
   --  what the rows scrolled), so the band over the content keeps its top
   --  at that row however far the rows scroll -- off screen included -- and
   --  its bottom follows the cursor; the scroll stops at its end.
   procedure Test_Marquee_Band_Follows_Scroll (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package L renames Files.Rendering.Layouts;
      Line      : constant Positive := 20;
      Max_Lines : constant Natural := 12;
      Origin_X  : constant Integer := 50;
      Pressed_Y : constant Integer := 300;
      Cursor_X  : constant Integer := 210;
      Cursor_Y  : constant Integer := 480;
      Origin_Y  : Integer := Pressed_Y;
      Lines     : Natural := 0;
      Pixels    : Natural := 0;
      Band      : L.Marquee_Band;
   begin
      for Step in 1 .. 10 loop
         declare
            Was : constant Natural := Pixels;
         begin
            Lines := L.Auto_Scrolled_Lines (Lines, 2, Max_Lines);
            Pixels := Lines * Line;
            Origin_Y := L.Follow_Marquee_Origin (Origin_Y, Was, Pixels);
         end;
         Band := L.Marquee_Band_Of (Origin_X, Origin_Y, Cursor_X, Cursor_Y, Pixels);
         Assert (Lines <= Max_Lines, "the auto-scroll stops at the end of the rows");
         Files_Suite.Support.Assert_Equal (Origin_Y, Pressed_Y - Integer (Pixels), "the origin rides its row up");
         Files_Suite.Support.Assert_Equal
           (Band.Content_Y, Natural (Pressed_Y), "the band's top stays on the pressed row in the content");
         Files_Suite.Support.Assert_Equal
           (Band.Content_Y + Band.Content_Height, Natural (Cursor_Y) + Pixels,
            "and its bottom is the cursor's row in the content");
         Files_Suite.Support.Assert_Equal
           (Band.Screen_Y, Natural (Integer'Max (0, Origin_Y)), "on screen it starts where the origin is, or the top");
         Assert (Band.Content_X = Natural (Origin_X) and then Band.Content_Width = Natural (Cursor_X - Origin_X)
                 and then Band.Screen_X = Band.Content_X and then Band.Screen_Width = Band.Content_Width,
                 "across, scrolling changes nothing");
      end loop;
      Files_Suite.Support.Assert_Equal (Lines, Max_Lines, "ten steps of two reach the end of twelve lines");

      --  Scrolled back up (a wheel turn the other way), the origin comes back
      --  down onto its row, and the band is the same over the content.
      declare
         Was : constant Natural := Pixels;
      begin
         Lines := L.Auto_Scrolled_Lines (Lines, -100, Max_Lines);
         Files_Suite.Support.Assert_Equal (Lines, 0, "scrolling up stops at the top");
         Pixels := Lines * Line;
         Origin_Y := L.Follow_Marquee_Origin (Origin_Y, Was, Pixels);
         Files_Suite.Support.Assert_Equal (Origin_Y, Pressed_Y, "the origin is back where it was pressed");
      end;

      --  A cursor above the origin: the band runs from the cursor down to it.
      Band := L.Marquee_Band_Of (Origin_X, Pressed_Y, Cursor_X, 100, 0);
      Assert (Band.Content_Y = 100 and then Band.Content_Height = Natural (Pressed_Y - 100),
              "a band dragged upward is normalised");
      --  A cursor past the window's top clamps to it.
      Band := L.Marquee_Band_Of (Origin_X, Pressed_Y, Cursor_X, -40, 0);
      Assert (Band.Screen_Y = 0 and then Band.Screen_Height = Natural (Pressed_Y), "a cursor above the window clamps");
   end Test_Marquee_Band_Follows_Scroll;

separate (Files_Suite.Rendering)
   --  The toolbar's glyphs are drawn from their .icon definitions, at
   --  sub-pixel precision, in the button's text colour: each one the shapes
   --  it was hand-drawn with before the definitions held them (a home's
   --  roof and walls, an arrow's head and shaft, a plus, a trash can), so
   --  moving them into the files left the toolbar looking as it did.
   procedure Test_Toolbar_Icons_Keep_Their_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      type Shape is record
         Is_Rect : Boolean;
         A, B, C, D, E, F : Natural := 0;
      end record;
      type Shape_List is array (Positive range <>) of Shape;

      function Tri (X1, Y1, X2, Y2, X3, Y3 : Natural) return Shape is (False, X1, Y1, X2, Y2, X3, Y3);
      function Rect (X, Y, W, H : Natural) return Shape is (True, X, Y, W, H, 0, 0);

      --  On the 16-unit grid, as the toolbar drew them by hand.
      function Shapes_Of (Id : String) return Shape_List is
        (if Id = "toolbar-home" then [Tri (2, 8, 8, 2, 14, 8), Rect (4, 8, 8, 5)]
         elsif Id = "toolbar-back" then [Tri (2, 8, 9, 2, 9, 14), Rect (8, 6, 6, 4)]
         elsif Id = "toolbar-forward" then [Tri (14, 8, 7, 2, 7, 14), Rect (2, 6, 6, 4)]
         elsif Id = "toolbar-parent" then [Tri (8, 2, 2, 9, 14, 9), Rect (6, 8, 4, 6)]
         elsif Id = "toolbar-create" then [Rect (7, 3, 2, 10), Rect (3, 7, 10, 2)]
         elsif Id = "toolbar-delete" then
           [Rect (6, 3, 4, 1), Rect (4, 5, 8, 2), Rect (5, 7, 1, 6), Rect (10, 7, 1, 6),
            Rect (5, 12, 6, 1), Rect (7, 8, 1, 4), Rect (9, 8, 1, 4)]
         else [1 .. 0 => Tri (0, 0, 0, 0, 0, 0)]);

      Frame : constant Frame_Commands := Build_Frame_Commands
        (Sample_Snapshot (6, Files.Preference_Types.Details), Width => 1200, Height => 800, Line_Height => 20);
      Toolbar_Icons : Natural := 0;
   begin
      for Icon of Frame.Icons loop
         declare
            Id : constant String := To_String (Icon.Icon_Id);
            Shapes : constant Shape_List := Shapes_Of (Id);
            Wanted : Guikit.Draw.Triangle_Command_Vectors.Vector;
            Found  : Natural := 0;

            function GX (G : Natural) return Float is (Float (Icon.X) + Float (Icon.Size * G) / 16.0);
            function GY (G : Natural) return Float is (Float (Icon.Y) + Float (Icon.Size * G) / 16.0);

            function Same (Left, Right : Guikit.Draw.Triangle_Command) return Boolean is
              (abs (Left.X1 - Right.X1) < 0.001 and then abs (Left.Y1 - Right.Y1) < 0.001
               and then abs (Left.X2 - Right.X2) < 0.001 and then abs (Left.Y2 - Right.Y2) < 0.001
               and then abs (Left.X3 - Right.X3) < 0.001 and then abs (Left.Y3 - Right.Y3) < 0.001);

            function In_X (V : Float) return Boolean is
              (V >= Float (Icon.X) and then V <= Float (Icon.X + Icon.Size));
            function In_Y (V : Float) return Boolean is
              (V >= Float (Icon.Y) and then V <= Float (Icon.Y + Icon.Size));

            function Inside (Tri : Guikit.Draw.Triangle_Command) return Boolean is
              (In_X (Tri.X1) and then In_X (Tri.X2) and then In_X (Tri.X3)
               and then In_Y (Tri.Y1) and then In_Y (Tri.Y2) and then In_Y (Tri.Y3));
         begin
            if Shapes'Length > 0 then
               Toolbar_Icons := Toolbar_Icons + 1;
               for S of Shapes loop
                  if S.Is_Rect then
                     Wanted.Append
                       (Guikit.Draw.Triangle_Command'
                          (GX (S.A), GY (S.B), GX (S.A + S.C), GY (S.B), GX (S.A + S.C), GY (S.B + S.D),
                           others => <>));
                     Wanted.Append
                       (Guikit.Draw.Triangle_Command'
                          (GX (S.A), GY (S.B), GX (S.A + S.C), GY (S.B + S.D), GX (S.A), GY (S.B + S.D),
                           others => <>));
                  else
                     Wanted.Append
                       (Guikit.Draw.Triangle_Command'
                          (GX (S.A), GY (S.B), GX (S.C), GY (S.D), GX (S.E), GY (S.F), others => <>));
                  end if;
               end loop;
               for Drawn of Frame.Triangles loop
                  if Inside (Drawn) then
                     Found := Found + 1;
                     Assert
                       (Drawn.Color in Guikit.Draw.Text_Color | Guikit.Draw.Disabled_Text_Color,
                        Id & " is drawn in the button's text colour");
                     Assert
                       ((for some W of Wanted => Same (W, Drawn)),
                        Id & " draws only the shapes it was drawn with");
                  end if;
               end loop;
               Files_Suite.Support.Assert_Equal
                 (Found, Natural (Wanted.Length), Id & " draws each of its shapes, once");
            end if;
         end;
      end loop;
      Files_Suite.Support.Assert_Equal (Toolbar_Icons, 6, "the toolbar draws its six glyphs");
   end Test_Toolbar_Icons_Keep_Their_Shapes;

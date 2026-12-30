separate (Files_Suite.Rendering)
   --  The toolbar's glyphs are drawn from their .icon definitions, at
   --  sub-pixel precision, in the button's text colour: each one the shapes
   --  its definition holds (a home's roof and walls, an arrow's head and
   --  shaft in thin strokes, a plus, a trash can), inside its button's icon.
   procedure Test_Toolbar_Icons_Keep_Their_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      type Shape is record
         Is_Rect : Boolean;
         A, B, C, D, E, F : Natural := 0;
      end record;
      type Shape_List is array (Positive range <>) of Shape;

      function Tri (X1, Y1, X2, Y2, X3, Y3 : Natural) return Shape is (False, X1, Y1, X2, Y2, X3, Y3);
      function Rect (X, Y, W, H : Natural) return Shape is (True, X, Y, W, H, 0, 0);

      --  On the definitions' 64-unit grid.
      function Shapes_Of (Id : String) return Shape_List is
        (if Id = "toolbar-home" then
           [Tri (32, 12, 10, 32, 10, 39), Tri (32, 12, 10, 39, 32, 19), Tri (32, 12, 54, 32, 54, 39),
            Tri (32, 12, 54, 39, 32, 19), Rect (16, 31, 5, 21), Rect (43, 31, 5, 21), Rect (16, 47, 32, 5),
            Rect (28, 37, 8, 10)]
         elsif Id = "toolbar-tree" then
           [Rect (10, 12, 20, 10), Rect (17, 22, 5, 27), Rect (22, 29, 11, 5), Rect (22, 44, 11, 5),
            Rect (33, 27, 21, 10), Rect (33, 42, 21, 10)]
         elsif Id = "toolbar-back" then
           [Rect (14, 29, 40, 6), Tri (10, 32, 26, 16, 30, 20), Tri (10, 32, 30, 20, 14, 36),
            Tri (10, 32, 26, 48, 30, 44), Tri (10, 32, 30, 44, 14, 28)]
         elsif Id = "toolbar-forward" then
           [Rect (10, 29, 40, 6), Tri (54, 32, 38, 16, 34, 20), Tri (54, 32, 34, 20, 50, 36),
            Tri (54, 32, 38, 48, 34, 44), Tri (54, 32, 34, 44, 50, 28)]
         elsif Id = "toolbar-parent" then
           [Rect (29, 14, 6, 40), Tri (32, 10, 16, 26, 20, 30), Tri (32, 10, 20, 30, 36, 14),
            Tri (32, 10, 48, 26, 44, 30), Tri (32, 10, 44, 30, 28, 14)]
         elsif Id = "toolbar-create" then [Rect (29, 12, 6, 40), Rect (12, 29, 40, 6)]
         elsif Id = "toolbar-delete" then
           [Rect (13, 18, 38, 5), Rect (26, 12, 12, 4), Rect (26, 12, 4, 6), Rect (34, 12, 4, 6),
            Rect (17, 23, 5, 29), Rect (42, 23, 5, 29), Rect (17, 47, 30, 5), Rect (27, 28, 4, 15),
            Rect (33, 28, 4, 15)]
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

            function GX (G : Natural) return Float is (Float (Icon.X) + Float (Icon.Size * G) / 64.0);
            function GY (G : Natural) return Float is (Float (Icon.Y) + Float (Icon.Size * G) / 64.0);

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
      Files_Suite.Support.Assert_Equal (Toolbar_Icons, 7, "the toolbar draws its seven glyphs");
   end Test_Toolbar_Icons_Keep_Their_Shapes;

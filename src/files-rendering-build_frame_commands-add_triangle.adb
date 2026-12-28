separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Triangle
     (X1    : Float;
      Y1    : Float;
      X2    : Float;
      Y2    : Float;
      X3    : Float;
      Y3    : Float;
      Color : Render_Color)
   is
      type Corner is record
         X, Y : Float;
      end record;
   begin
      if Layout.Width = 0 or else Layout.Height = 0 then
         return;
      end if;

      --  Triangle commands have no clip rectangle in the draw protocol.
      --  Suppress a partially off-frame primitive instead of handing the
      --  backend coordinates outside its framebuffer; callers scale their
      --  geometry down first when a partial compact rendering is useful.
      if X1 < 0.0 or else X1 > Float (Layout.Width)
        or else X2 < 0.0 or else X2 > Float (Layout.Width)
        or else X3 < 0.0 or else X3 > Float (Layout.Width)
        or else Y1 < 0.0 or else Y1 > Float (Layout.Height)
        or else Y2 < 0.0 or else Y2 > Float (Layout.Height)
        or else Y3 < 0.0 or else Y3 > Float (Layout.Height)
      then
         return;
      end if;

      declare
         Limit   : constant Float := Float (Triangles_To);
         Corners : constant array (0 .. 2) of Corner := [(X1, Y1), (X2, Y2), (X3, Y3)];
         --  The part above the limit: up to four corners.
         Kept    : array (1 .. 4) of Corner;
         Count   : Natural := 0;

         procedure Keep (Point : Corner) is
         begin
            Count := Count + 1;
            Kept (Count) := Point;
         end Keep;
      begin
         for Index in Corners'Range loop
            declare
               From : Corner renames Corners (Index);
               To   : Corner renames Corners ((Index + 1) mod 3);
            begin
               if From.Y <= Limit then
                  Keep (From);
               end if;
               --  An edge across the limit is cut where it meets it.
               if (From.Y < Limit and then To.Y > Limit) or else (From.Y > Limit and then To.Y < Limit) then
                  Keep ((From.X + (To.X - From.X) * (Limit - From.Y) / (To.Y - From.Y), Limit));
               end if;
            end;
         end loop;
         for Last in 3 .. Count loop
            Result.Triangles.Append
              (Triangle_Command'
                 (X1    => Kept (1).X,
                  Y1    => Kept (1).Y,
                  X2    => Kept (Last - 1).X,
                  Y2    => Kept (Last - 1).Y,
                  X3    => Kept (Last).X,
                  Y3    => Kept (Last).Y,
                  Color => Color));
         end loop;
      end;
   end Add_Triangle;

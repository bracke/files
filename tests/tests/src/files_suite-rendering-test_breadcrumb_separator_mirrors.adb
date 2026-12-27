with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  The breadcrumb separator is a chevron drawn as shapes, four triangles
   --  each, which a mirrored frame turns with everything else: no '>' is set
   --  as text for it. A folder named '>' is a name, drawn as it is and never
   --  marked to be mirrored.
   procedure Test_Breadcrumb_Separator_Mirrors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      function Frame_For (Path : String) return Frame_Commands is
         Snap : View_Snapshot := Sample_Snapshot (0, Files.Preference_Types.Details);
      begin
         Snap.Breadcrumb_Segments := Files.Breadcrumbs.Segments (Path);
         return Build_Frame_Commands (Snap, 1000, 800, 20);
      end Frame_For;

      function Muted_Triangles (Frame : Frame_Commands) return Natural is
         Count : Natural := 0;
      begin
         for Triangle of Frame.Triangles loop
            if Triangle.Color = Muted_Text_Color then
               Count := Count + 1;
            end if;
         end loop;
         return Count;
      end Muted_Triangles;

      Short : constant Frame_Commands := Frame_For ("/home");
      Long  : constant Frame_Commands := Frame_For ("/home/>/files");
      Names : Natural := 0;
   begin
      for Command of Long.Text loop
         if To_String (Command.Text) = ">" then
            Names := Names + 1;
            Assert (not Command.Mirror_Glyph, "a folder named '>' keeps its name in a mirrored frame");
         end if;
      end loop;
      Assert (Names = 1, "only the folder named '>' is set as text, the separators are not:" & Names'Image);
      Files_Suite.Support.Assert_Equal
        (Muted_Triangles (Long) - Muted_Triangles (Short),
         2 * 4,
         "each further separator is a chevron of four triangles");
      --  The chevron sits in the middle of the room between two segments,
      --  its blank on either side three tenths less than of three characters.
      declare
         Line    : constant := 20;
         Advance : constant Positive := Guikit.Layout.Caret_Advance_Width (Line);
         Snap    : View_Snapshot := Sample_Snapshot (0, Files.Preference_Types.Details);
         Left    : Float := Float'Last;
         Right   : Float := 0.0;
      begin
         Snap.Breadcrumb_Segments := Files.Breadcrumbs.Segments ("/home/files");
         declare
            Rows   : constant Breadcrumb_Segment_Layout_Vectors.Vector :=
              Calculate_Breadcrumb_Layout (Snap, 1000, Line);
            Ends   : constant Float := Float (Rows (1).X + Rows (1).Width);
            Starts : constant Float := Float (Rows (2).X);
            Before : Float;
         begin
            for Triangle of Build_Frame_Commands (Snap, 1000, 800, Line).Triangles loop
               if Triangle.Color = Muted_Text_Color and then Triangle.X1 in Ends .. Starts then
                  Left  := Float'Min (Left, Float'Min (Triangle.X1, Float'Min (Triangle.X2, Triangle.X3)));
                  Right := Float'Max (Right, Float'Max (Triangle.X1, Float'Max (Triangle.X2, Triangle.X3)));
               end if;
            end loop;
            Before := (3.0 * Float (Advance) - (Right - Left)) / 2.0;
            Assert (abs ((Left - Ends) - (Starts - Right)) < 0.01, "as much blank before the chevron as after it");
            Assert (abs ((Left - Ends) / Before - 0.7) < 0.05,
                    "three tenths less blank than it had:" & Float'Image ((Left - Ends) / Before));
         end;
      end;
   end Test_Breadcrumb_Separator_Mirrors;

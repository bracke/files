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
   end Test_Breadcrumb_Separator_Mirrors;

with Files.File_Types;
with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  A program's icon is a page as grey as any other, its symbol in the
   --  program colour: on a page of that colour the symbol does not show.
   procedure Test_Program_Icon_Shows_Its_Symbol (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snap : View_Snapshot := Sample_Snapshot (1, Files.Preference_Types.Large_Icons);
   begin
      Snap.Items (1).Kind := Files.Types.Executable_Item;
      Snap.Items (1).Icon := Files.File_Types.Executable_Icon;
      Snap.Items (1).Thumbnail_Available := False;
      declare
         Frame : constant Frame_Commands := Build_Frame_Commands (Snap, 900, 600, 20);
      begin
         Assert
           ((for some Shape of Frame.Triangles => Shape.Color = Guikit.Draw.Icon_Program_Color),
            "the symbol has the program colour");
         Assert
           ((for all Shape of Frame.Rectangles => Shape.Color /= Guikit.Draw.Icon_Program_Color),
            "and the page does not");
         Assert
           ((for some Shape of Frame.Rectangles => Shape.Color = Guikit.Draw.Icon_Document_Color),
            "the page is a document's");
      end;
   end Test_Program_Icon_Shows_Its_Symbol;

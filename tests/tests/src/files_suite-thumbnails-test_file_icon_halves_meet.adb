with Guikit.Draw;
with Files_Suite.Listings;
with Files.Preference_Types;
separate (Files_Suite.Thumbnails)
   procedure Test_File_Icon_Halves_Meet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Draw.Render_Color;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
   begin
      --  The page of a file icon (text.icon, unknown.icon) is two rectangles
      --  side by side, the right one starting below the folded corner. Each
      --  size once rounded down on its own, so at most icon sizes a pixel
      --  column stayed empty between them: a bar down the middle of the icon.
      Reset_Root;
      Write_File (Join (Root, "notes.txt"), "text");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      for Mode in Files.Preference_Types.View_Mode loop
         Files.Model.Set_View_Mode (Model, Mode);
         declare
            Frame : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands
                (Files.Rendering.Build_Snapshot (Model, Settings),
                 Width       => 1000,
                 Height      => 800,
                 Line_Height => 20);
            Meeting : Natural := 0;
            Gapped  : Natural := 0;
         begin
            --  A page's halves: same colour and bottom edge, the right one
            --  shorter (it starts under the fold) and beside the left one.
            for A of Frame.Rectangles loop
               for B of Frame.Rectangles loop
                  if A.Color = B.Color
                    and then A.Width > 1 and then B.Width > 1
                    and then B.Y > A.Y
                    and then A.Y + A.Height = B.Y + B.Height
                    and then B.X >= A.X + A.Width
                    and then B.X <= A.X + A.Width + 1
                  then
                     if B.X = A.X + A.Width then
                        Meeting := Meeting + 1;
                     else
                        Gapped := Gapped + 1;
                     end if;
                  end if;
               end loop;
            end loop;
            Assert
              (Meeting > 0,
               "a file icon's page halves are found in view mode " & Files.Preference_Types.View_Mode'Image (Mode));
            Files_Suite.Support.Assert_Equal
              (Gapped, 0, "no pixel gap between a file icon's page halves in view mode "
               & Files.Preference_Types.View_Mode'Image (Mode));
         end;
      end loop;
   end Test_File_Icon_Halves_Meet;

with Files.Preference_Types;
with Guikit.Draw;
separate (Files_Suite.Rendering)
   --  hostkit saturates a volume's capacity to Long_Long_Integer'Last when
   --  blocks times block size overflows (a vast network mount). The space
   --  bar multiplied the used bytes by its width and raised, so the window
   --  stopped drawing for as long as that folder was open. The meter is
   --  drawn as it should be: full (and red) when nothing is free, two thirds
   --  full when a third is, and never wider than its track.
   procedure Test_Huge_Volume_Meter_Draws (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snapshot : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Details);
      Track    : Guikit.Draw.Rectangle_Command;
      Found    : Boolean := False;
   begin
      Snapshot.Free_Space_Known := True;
      Snapshot.Show_Space_Bar := True;
      Snapshot.Total_Space_Bytes := Long_Long_Integer'Last;
      Snapshot.Free_Space_Bytes := 0;
      declare
         Frame : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 700, 20);
      begin
         --  Nothing free: the fill is red, and it covers its track whole.
         for Fill of Frame.Rectangles loop
            if Fill.Color = Guikit.Draw.Error_Text_Color then
               for Candidate of Frame.Rectangles loop
                  if Candidate.Color = Guikit.Draw.Input_Color and then Candidate.X = Fill.X
                    and then Candidate.Y = Fill.Y and then Candidate.Height = Fill.Height
                  then
                     Track := Candidate;
                     Found := True;
                     Files_Suite.Support.Assert_Equal
                       (Fill.Width, Candidate.Width, "a full volume fills its meter to the end");
                  end if;
               end loop;
            end if;
         end loop;
         Assert (Found and then Track.Width > 0, "the frame with a saturated volume draws its meter, red and full");
      end;
      Snapshot.Free_Space_Bytes := Long_Long_Integer'Last / 3;
      declare
         Frame  : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 700, 20);
         Filled : Boolean := False;
      begin
         --  A third free: on the same track, a fill two thirds of its width.
         for Fill of Frame.Rectangles loop
            if Fill.Color = Guikit.Draw.Selection_Color and then Fill.X = Track.X and then Fill.Y = Track.Y
              and then Fill.Height = Track.Height
            then
               Filled := True;
               Assert (Fill.Width <= Track.Width, "the fill is never wider than its track");
               Assert (abs (Fill.Width * 3 - Track.Width * 2) <= 3,
                       "two thirds used fills two thirds of the meter:" & Fill.Width'Image & " of"
                       & Track.Width'Image);
            end if;
         end loop;
         Assert (Filled, "a partly used saturated volume draws its fill too");
      end;
   end Test_Huge_Volume_Meter_Draws;

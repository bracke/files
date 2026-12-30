with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  A wide bar shows the labelled counts; a narrow one drops the labels and
   --  parts the three numbers with middle dots. Both count the visible items
   --  first, then the hidden and the selected ones.
   procedure Test_Counts_Compact_When_Narrow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Dot     : constant String := " " & Character'Val (16#C2#) & Character'Val (16#B7#) & " ";
      Snap    : View_Snapshot := Sample_Snapshot (5, Files.Preference_Types.Details);
      Vis_Lbl : constant String := Files.Localization.Text ("status.visible");

      function Bottom_Has
        (Frame : Frame_Commands; Layout : Guikit.Draw.Layout_Metrics; Sub : String) return Boolean
      is
         Bottom_Y : constant Natural := Layout.Height - Layout.Bottom_Bar_Height;
      begin
         for C of Frame.Text loop
            if C.Y >= Bottom_Y and then Ada.Strings.Fixed.Index (To_String (C.Text), Sub) > 0 then
               return True;
            end if;
         end loop;
         return False;
      end Bottom_Has;
   begin
      Snap.Visible_Count := 5;
      Snap.Hidden_Count := 7;
      Snap.Selected_Count := 0;
      declare
         Layout : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snap, 1000, 800, 20);
         Frame  : constant Frame_Commands := Build_Frame_Commands (Snap, 1000, 800, 20);
      begin
         Assert (Bottom_Has (Frame, Layout, Vis_Lbl), "a wide bar shows the labelled counts");
         Assert (Bottom_Has
                   (Frame, Layout, "5 " & Vis_Lbl & "  7 " & Files.Localization.Text ("status.hidden") & "  0 "),
                 "visible, hidden and selected, in this order");
      end;
      declare
         Layout : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snap, 520, 800, 20);
         Frame  : constant Frame_Commands := Build_Frame_Commands (Snap, 520, 800, 20);
      begin
         Assert (not Bottom_Has (Frame, Layout, Vis_Lbl), "a narrow bar drops the count labels");
         Assert (Bottom_Has (Frame, Layout, "5" & Dot & "7" & Dot & "0"),
                 "a narrow bar parts the numbers with middle dots, in the same order");
         Assert (not Bottom_Has (Frame, Layout, "/"), "a narrow bar shows no slash");
      end;
   end Test_Counts_Compact_When_Narrow;

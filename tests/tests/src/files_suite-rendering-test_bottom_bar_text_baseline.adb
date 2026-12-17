with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  Every text element in the bottom bar sits on a single shared baseline,
   --  so nothing looks vertically off-centre relative to the rest of the bar.
   --  The view-mode chooser draws pictures, not words: its three cells set no
   --  text, and are named to a screen reader as selectable tabs.
   procedure Test_Bottom_Bar_Text_Baseline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snapshot : constant View_Snapshot := Sample_Snapshot (5, Files.Preference_Types.Details);
      Layout   : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snapshot, 1000, 800, 20);
      Frame    : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 800, 20);
      Bottom_Y : constant Natural := Layout.Height - Layout.Bottom_Bar_Height;
      Baseline : Integer := -1;
      Named    : Natural := 0;

      function Is_View_Name (Text : String) return Boolean is
        (Text = "Small" or else Text = "Large" or else Text = "Details");
   begin
      for C of Frame.Text loop
         if C.Y >= Bottom_Y then
            if Baseline < 0 then
               Baseline := C.Y;
            else
               Files_Suite.Support.Assert_Equal
                 (C.Y,
                  Baseline,
                  "all bottom-bar text shares a single vertical baseline");
            end if;
            Assert (not Is_View_Name (To_String (C.Text)), "the view-mode chooser sets no words");
         end if;
      end loop;
      for Node of Frame.Accessibility loop
         if Node.Y >= Bottom_Y and then Is_View_Name (To_String (Node.Name)) then
            Named := Named + 1;
         end if;
      end loop;
      Assert (Baseline >= 0, "the bottom bar draws text");
      Assert (Named = 3, "the three view-mode cells are named to a screen reader:" & Named'Image);
   end Test_Bottom_Bar_Text_Baseline;

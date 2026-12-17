with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  The column dividers mark the header, where a column is resized: they stop
   --  at its bottom and leave the rows unbroken, never descending into the
   --  list, the empty space below it or the bottom bar.
   procedure Test_Detail_Separators_Within_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      --  Bottom edge (Y + Height) of the tallest column divider, or 0 when none.
      --  Dividers are 1px, border-coloured, and begin at the content top (just
      --  inside the main region), which distinguishes them from the bottom-bar
      --  borders far below.
      function Max_Divider_Bottom
        (Frame : Frame_Commands; Layout : Guikit.Draw.Layout_Metrics) return Natural
      is
         Result : Natural := 0;
      begin
         for Rect of Frame.Rectangles loop
            if Rect.Width = 1 and then Rect.Color = Border_Color
              and then Rect.Y >= Layout.Main_Y and then Rect.Y < Layout.Main_Y + 20
            then
               Result := Natural'Max (Result, Rect.Y + Rect.Height);
            end if;
         end loop;
         return Result;
      end Max_Divider_Bottom;
   begin
      --  Overflow: the last row is off-screen, yet the dividers stop within the
      --  content, never running into the bottom bar.
      declare
         Snapshot : constant View_Snapshot := Sample_Snapshot (40, Files.Preference_Types.Details);
         Layout   : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snapshot, 1000, 800, 20);
         Frame    : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 800, 20);
         Bottom   : constant Natural := Max_Divider_Bottom (Frame, Layout);
      begin
         Assert (Bottom > Layout.Main_Y, "the overflowing details view emits column dividers");
         Assert (Bottom <= Layout.Main_Y + Layout.Main_Height,
                 "dividers stay within the content area, not into the bottom bar");
      end;

      --  The dividers stop exactly where the first row starts: at the
      --  header's bottom.
      declare
         Snapshot : constant View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Details);
         Layout   : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snapshot, 1000, 800, 20);
         Items    : constant Item_Layout_Vectors.Vector :=
           Calculate_Item_Layout (Snapshot, Layout, 20);
         First    : constant Item_Layout := Items.Element (Items.First_Index);
         Frame    : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 800, 20);
         Bottom   : constant Natural := Max_Divider_Bottom (Frame, Layout);
      begin
         Files_Suite.Support.Assert_Equal
           (Bottom,
            First.Y,
            "the divider stops exactly at the header's bottom, where the first row starts");
         Assert (Bottom < Layout.Main_Y + Layout.Main_Height,
                 "the dividers end well above the content bottom");
      end;
   end Test_Detail_Separators_Within_Content;

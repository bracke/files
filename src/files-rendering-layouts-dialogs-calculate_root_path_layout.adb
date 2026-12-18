separate (Files.Rendering.Layouts.Dialogs)
   function Calculate_Root_Path_Layout
     (Snapshot : View_Snapshot;
      Layout   : Root_Selector_Layout)
      return Root_Path_Layout_Vectors.Vector
   is
      Result       : Root_Path_Layout_Vectors.Vector;
      Root_Count   : constant Natural := Natural (Snapshot.Roots.Length);
      Content_H    : constant Natural :=
        (if Layout.Height > Guikit.Layout.Saturating_Multiply (Layout.Padding, 2)
         then Layout.Height - Guikit.Layout.Saturating_Multiply (Layout.Padding, 2)
         else 0);
      Horizontal_Padding : constant Natural :=
        Natural'Min (Layout.Padding, Layout.Width / 2);
      Content_W    : constant Natural :=
        Layout.Width - Guikit.Layout.Saturating_Multiply (Horizontal_Padding, 2);
      --  Fully visible rows only: the keyboard selection must never land on
      --  the half-hidden last row the dropdown clips.
      Visible_Rows : constant Natural :=
        (if Layout.Row_Height = 0 then 0
         else Natural'Max (1, Content_H / Layout.Row_Height));
      Start_Index  : Natural := 1;
      Selected_Index : Natural := Snapshot.Root_Selected_Index;
   begin
      if not Snapshot.Root_Selector_Open
        or else Layout.Row_Height = 0
        or else Root_Count = 0
      then
         return Result;
      end if;

      if Selected_Index > Root_Count then
         Selected_Index := Root_Count;
      end if;

      if Visible_Rows > 0 and then Selected_Index > Visible_Rows then
         Start_Index := Selected_Index - Visible_Rows + 1;
      end if;

      if Start_Index > Root_Count then
         Start_Index := Root_Count;
      end if;

      for Index in Start_Index .. Root_Count loop
         declare
            Row_Y : constant Natural :=
              Guikit.Layout.Saturating_Add
                (Guikit.Layout.Saturating_Add (Layout.Y, Layout.Padding),
                 Guikit.Layout.Saturating_Multiply (Natural (Index - Start_Index), Layout.Row_Height));
            Layout_End_Y : constant Natural :=
              Guikit.Layout.Saturating_Add
                (Layout.Y,
                 (if Layout.Height > Layout.Padding then Layout.Height - Layout.Padding else 0));
         begin
            exit when Row_Y >= Layout_End_Y;
            --  A row that does not fit whole is left out: cut short it has
            --  room for its background only. The first is kept in a view
            --  too short for even one.
            exit when not Result.Is_Empty and then Layout_End_Y - Row_Y < Layout.Row_Height;
            declare
               Remaining : constant Natural := Layout_End_Y - Row_Y;
               Row_H     : constant Natural := Natural'Min (Layout.Row_Height, Remaining);
            begin
               Result.Append
                 (Root_Path_Layout'
                    (Root_Index => Index,
                     X          => Guikit.Layout.Saturating_Add (Layout.X, Horizontal_Padding),
                     Y          => Row_Y,
                     Width      => Content_W,
                     Height     => Row_H,
                     Selected   => Index = Selected_Index));
            end;
         end;
      end loop;

      return Result;
   end Calculate_Root_Path_Layout;

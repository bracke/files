with Files.Preference_Types;
separate (Files.Rendering.Layouts)
   function Place_Item_Layout
     (Snapshot      : View_Snapshot;
      Layout        : Layout_Metrics;
      Line_Height   : Positive;
      Whole_Content : Boolean := False;
      Window_Top    : Natural := 0;
      Window_Height : Natural := 0;
      Extra_Height  : Natural := 0)
      return Placed_Item_Layout
   is
      --  The items' own line height; the window's sizes the header above.
      Item_Line : constant Positive := Item_Line_Height (Line_Height, Snapshot.View_Mode, Snapshot.Icon_Zoom);
      Icon_Part : constant Positive := Item_Icon_Zoom (Snapshot.View_Mode, Snapshot.Icon_Zoom);

      --  The rows as the grid places them.
      function Plain return Placed_Item_Layout
      is
         Content : constant Content_Rectangle := Main_Content_Rect (Layout);
         Content_X : constant Natural := Content.X;
         Content_Y : constant Natural := Content.Y;
         Content_W : constant Natural := Content.Width;
         Content_H : constant Natural := Content.Height;
         Main_View : constant Main_View_Layout :=
           Calculate_Main_View_Layout (Snapshot, Layout, Line_Height);

         --  Snapshot-derived inputs the component cannot compute itself: the detail
         --  column geometry (with the drawn-row padding) and the neutral item list.
         Geometry : Detail_Column_Geometry_Array :=
           Compute_Detail_Columns
             (Snapshot.Detail_Columns_Visible,
              Snapshot.Detail_Column_Widths,
              Snapshot.Detail_Column_Order,
              Content_X,
              Content_W,
              Item_Line,
              Details_Row_Padding (Item_Line));
         View : constant Guikit.Item_Grid.View_Kind := Grid_View (Snapshot.View_Mode);
         Columns : Guikit.Item_Grid.Detail_Column_Bounds;
         Folder  : Detail_Column_Geometry;
         Found   : Detail_Column_Geometry;

         --  The columns the grid draws; files draws the media ones itself.
         subtype Grid_Column is Files.Preference_Types.Detail_Column
           range Files.Preference_Types.Name_Column .. Files.Preference_Types.Permissions_Column;

         --  By name, so a reordered or extended enum on either side fails to
         --  compile instead of mislabelling columns.
         function As_Grid_Column (C : Grid_Column) return Guikit.Item_Grid.Detail_Column is
           (case C is
               when Files.Preference_Types.Name_Column        => Guikit.Item_Grid.Name_Column,
               when Files.Preference_Types.Modified_Column    => Guikit.Item_Grid.Modified_Column,
               when Files.Preference_Types.Size_Column        => Guikit.Item_Grid.Size_Column,
               when Files.Preference_Types.Filetype_Column    => Guikit.Item_Grid.Filetype_Column,
               when Files.Preference_Types.Created_Column     => Guikit.Item_Grid.Created_Column,
               when Files.Preference_Types.Permissions_Column => Guikit.Item_Grid.Permissions_Column);

         --  Read in place: only the cells on screen ask for their name.
         function Visible_Index_At (Position : Positive) return Natural is
           (Snapshot.Items.Constant_Reference (Position).Visible_Index);
         function Is_Header_At (Position : Positive) return Boolean is
           (Snapshot.Items.Constant_Reference (Position).Is_Group_Header);
         function Label_At (Position : Positive) return String is
           (To_String (Snapshot.Items.Constant_Reference (Position).Name));
      begin
         Place_Result_Columns (Snapshot, Item_Line, Geometry, Folder, Found);
         for C in Grid_Column loop
            Columns (As_Grid_Column (C)) := (X => Geometry (C).X, Width => Geometry (C).Width);
         end loop;

         if Whole_Content and then Window_Height > 0 then
            --  Only the band's cells, still at their unscrolled places: the
            --  grid lays out what is on screen, so it is scrolled to the band
            --  (less a cell, for one the band's top cuts) while its top moves
            --  down by as much, which leaves every placed cell where the
            --  unscrolled content has it. The header row and a cell's worth
            --  more below keep the band's last row whole.
            declare
               Cell   : constant Guikit.Item_Grid.Cell_Metrics :=
                 Metrics_For (Snapshot.View_Mode, Content_W, Line_Height, Snapshot.Icon_Zoom);
               Margin : constant Natural :=
                 Guikit.Layout.Saturating_Add (Cell.Height, Line_Height * 2);
               Top    : constant Natural := (if Window_Top > Content_Y then Window_Top - Content_Y else 0);
               Shift  : constant Natural := (if Top > Margin then Top - Margin else 0);
            begin
               return Guikit.Item_Grid.Place_Layout
                 (Count            => Natural (Snapshot.Items.Length),
                  Visible_Index_At => Visible_Index_At'Access,
                  Is_Header_At     => Is_Header_At'Access,
                  Label_At         => Label_At'Access,
                  View             => View,
                  Content_X        => Content_X,
                  Content_Y        => Guikit.Layout.Saturating_Add (Content_Y, Shift),
                  Content_W        => Content_W,
                  Content_H        =>
                    Guikit.Layout.Saturating_Add
                      (Guikit.Layout.Saturating_Add (Top - Shift, Window_Height),
                       Guikit.Layout.Saturating_Add (Margin, Margin)),
                  Columns          => Columns,
                  Scroll_Pixels    => Shift,
                  Line_Height      => Item_Line,
                  Icon_Zoom        => Icon_Part,
                  Header_Line_Height => Line_Height);
            end;
         end if;

         return Guikit.Item_Grid.Place_Layout
           (Count            => Natural (Snapshot.Items.Length),
            Visible_Index_At => Visible_Index_At'Access,
            Is_Header_At     => Is_Header_At'Access,
            Label_At         => Label_At'Access,
            View             => View,
            Content_X        => Content_X,
            Content_Y        => Content_Y,
            Content_W        => Content_W,
            Content_H        =>
              --  The whole content below the header: the viewport plus all
              --  that scrolls, whatever the header takes.
              (if Whole_Content then Content_H + Main_View.Content_Height
               else Guikit.Layout.Saturating_Add
                      (Content_H, Guikit.Layout.Saturating_Add (Main_View.Row_Spare, Extra_Height))),
            Columns          => Columns,
            Scroll_Pixels    => (if Whole_Content then 0 else Main_View.Scroll_Pixels),
            Line_Height      => Item_Line,
            Icon_Zoom        => Icon_Part,
            Header_Line_Height => Line_Height);
      end Plain;

      Result : Placed_Item_Layout := Plain;
      Arrow  : constant Positive := Folder_Arrow_Width (Item_Line);
      Bottom : constant Natural := Guikit.Layout.Saturating_Add (Layout.Main_Y, Layout.Main_Height);
   begin
      --  A last row short of its empty margin (Row_Spare) ends with the view.
      if not Whole_Content and then Extra_Height = 0 then
         for Cell of Result.Cells loop
            if Cell.Y < Bottom then
               Cell.Height := Natural'Min (Cell.Height, Bottom - Cell.Y);
            end if;
         end loop;
      end if;

      --  Where folders open in place, each row's icon and name move right
      --  to leave room for a folder's arrow, a level's more for each level
      --  deeper; the other columns stay.
      if Snapshot.View_Mode = Files.Preference_Types.Details and then Snapshot.Folders_Open_In_Place then
         for Offset in 0 .. Natural (Result.Cells.Length) - 1 loop
            declare
               Cell   : Item_Layout renames Result.Cells.Reference (Offset + 1);
               Row    : Item_Snapshot renames Snapshot.Items.Constant_Reference (Result.First + Offset);
               Indent : constant Natural :=
                 Natural'Min (Guikit.Layout.Saturating_Multiply (Arrow, Row.Depth + 1), Cell.Text_Width);
            begin
               if not Row.Is_Group_Header and then Cell.Height > 0 then
                  Cell.Icon_X := Guikit.Layout.Saturating_Add (Cell.Icon_X, Indent);
                  Cell.Text_X := Guikit.Layout.Saturating_Add (Cell.Text_X, Indent);
                  Cell.Text_Width := Cell.Text_Width - Indent;
               end if;
            end;
         end loop;
      end if;
      return Result;
   end Place_Item_Layout;

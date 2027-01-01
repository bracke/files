with Files.Preference_Types;
with Files.Rendering.Layouts.Details;
separate (Files.Rendering.Build_Frame_Commands)
   procedure Draw_Main_View is
      --  The Details list's columns for search results: the folder each is
      --  in, and where a content search found something.
      Header : constant Files.Rendering.Layouts.Details.Details_Header_Layout :=
        Files.Rendering.Layouts.Details.Details_Header_Geometry (Snapshot, Layout, Line_Height);
      Folder_Column : Detail_Column_Geometry renames Header.Folder;
      Found_Column  : Detail_Column_Geometry renames Header.Found;
      Columns       : Detail_Column_Geometry_Array renames Header.Columns;

      procedure Draw_Details_Header is separate;
      procedure Draw_Item (Index : Positive; Item_Rect : Item_Layout) is separate;

      --  Cut_Below takes the icons that start at or below Bottom out from
      --  First_Icon on: the badges of those left get their new places, and
      --  those of the ones taken out are forgotten.
      procedure Renumber_Badges (First_Icon : Positive; Bottom : Natural) is
         Removed : Natural := 0;
         Next    : Positive := First_Icon;
         Index   : Positive := 1;
      begin
         while Index <= Badges.Last_Index loop
            if Badges (Index).Icon >= First_Icon then
               while Next < Badges (Index).Icon loop
                  Removed := Removed + (if Result.Icons (Next).Y >= Bottom then 1 else 0);
                  Next := Next + 1;
               end loop;
            end if;
            if Badges (Index).Icon >= First_Icon and then Result.Icons (Badges (Index).Icon).Y >= Bottom then
               Badges.Delete (Index);
            else
               if Badges (Index).Icon >= First_Icon then
                  Badges (Index).Icon := Badges (Index).Icon - Removed;
               end if;
               Index := Index + 1;
            end if;
         end loop;
      end Renumber_Badges;

      --  The row after the last whole one, cut off where the view ends:
      --  rows fill the view to its last pixel, with no band left under them
      --  while there is more to scroll to. A pointer reaches it as far as
      --  it is seen (Layouts.Shown_Item_Layout); the keyboard and a screen
      --  reader keep to the whole rows.
      procedure Draw_Cut_Row is
         Next   : constant Positive := Guikit.Item_Grid.Last (Items) + 1;
         Bottom : constant Natural := Guikit.Layout.Saturating_Add (Layout.Main_Y, Layout.Main_Height);
      begin
         if Main_View.Row_Stride = 0 or else Next > Snapshot.Items.Last_Index then
            return;
         end if;
         declare
            Reaching        : constant Placed_Item_Layout :=
              Place_Item_Layout (Snapshot, Layout, Line_Height, Extra_Height => Main_View.Row_Stride);
            First_Rectangle : constant Positive := Result.Rectangles.Last_Index + 1;
            First_Text      : constant Positive := Result.Text.Last_Index + 1;
            First_Icon      : constant Positive := Result.Icons.Last_Index + 1;
            Nodes           : constant Ada.Containers.Count_Type := Result.Accessibility.Length;
            Tips            : constant Ada.Containers.Count_Type := Result.Tooltips.Length;
         begin
            Triangles_To := Bottom;
            for Index in Next .. Guikit.Item_Grid.Last (Reaching) loop
               Draw_Item (Index, Guikit.Item_Grid.Cell_At (Reaching, Index));
            end loop;
            Triangles_To := Natural'Last;
            Renumber_Badges (First_Icon, Bottom);
            Guikit.Widgets.Cut_Below
              (Result.Rectangles, Result.Text, Result.Icons, First_Rectangle, First_Text, First_Icon, Bottom);
            Result.Accessibility.Set_Length (Nodes);
            Result.Tooltips.Set_Length (Tips);
         end;
      end Draw_Cut_Row;
      procedure Draw_Column_Separators is separate;
      procedure Draw_Drag_Preview is separate;
      procedure Draw_Empty_State is separate;

      --  The items' text, from First_Text on, in the size of their zoom.
      procedure Mark_Zoomed (First_Text : Positive) is
      begin
         if Item_Text_Zoom (Snapshot.View_Mode, Snapshot.Icon_Zoom) /= 100 then
            for Index in First_Text .. Result.Text.Last_Index loop
               Result.Text (Index).Zoomed := True;
            end loop;
         end if;
      end Mark_Zoomed;

      First_Item_Text : Positive;
   begin
      if Snapshot.View_Mode = Files.Preference_Types.Details then
         Draw_Details_Header;
      end if;

      First_Item_Text := Result.Text.Last_Index + 1;
      for Index in Items.First .. Guikit.Item_Grid.Last (Items) loop
         Draw_Item (Index, Guikit.Item_Grid.Cell_At (Items, Index));
      end loop;
      Draw_Cut_Row;
      Mark_Zoomed (First_Item_Text);

      if Snapshot.View_Mode = Files.Preference_Types.Details and then not Snapshot.Items.Is_Empty then
         Draw_Column_Separators;
      end if;

      --  Rubber-band (marquee) selection rectangle: a translucent fill plus a
      --  solid selection-colored border over the grid while an empty-space drag
      --  is in progress. The items it touches are already drawn selected via the
      --  selection set, so this only shows the drag region itself.
      if Marquee_Active
        and then Marquee_W > 0
        and then Marquee_H > 0
        and then Width > 0
        and then Height > 0
      then
         Guikit.Widgets.Draw_Marquee
           (Rectangles   => Result.Rectangles,
            Clip_Width   => Layout.Width,
            Clip_Height  => Layout.Height,
            X            => Marquee_X,
            Y            => Marquee_Y,
            Width        => Marquee_W,
            Height       => Marquee_H);
      end if;

      if Has_Drag
        and then Drag_Item_Index /= 0
        and then not Snapshot.Items.Is_Empty
        and then Width > 0
        and then Height > 0
      then
         Draw_Drag_Preview;
      end if;

      if Empty_State_Key (Snapshot) /= "" and then Layout.Main_Width > 0 and then Layout.Main_Height > 0 then
         Draw_Empty_State;
      end if;

      if Main_View.Scrollbar_Visible then
         Add_Scrollbar
           (Main_View.Scrollbar_X,
            Main_View.Scrollbar_Y,
            Main_View.Scrollbar_Width,
            Main_View.Scrollbar_Track_Height,
            Main_View.Scrollbar_Thumb_Y,
            Main_View.Scrollbar_Height);
      end if;
   end Draw_Main_View;

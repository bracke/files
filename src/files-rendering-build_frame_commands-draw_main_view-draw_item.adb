with Files.Preference_Types;
separate (Files.Rendering.Build_Frame_Commands.Draw_Main_View)
   --  One item of the grid or list: nothing for an item the layout put off
   --  screen, a caption for a group header, otherwise the whole cell.
   procedure Draw_Item (Index : Positive; Item_Rect : Item_Layout) is
      Item      : Item_Snapshot renames Snapshot.Items (Index);
      Details   : constant Boolean := Snapshot.View_Mode = Files.Preference_Types.Details;
      --  The items' text is sized with their icons.
      Item_Line : constant Positive := Item_Line_Height (Line_Height, Snapshot.View_Mode, Snapshot.Icon_Zoom);

      --  Grouping band header: a non-selectable caption row. It draws its
      --  own subdued background and label and none of the per-item drawing
      --  (icon, columns, selection, hover).
      procedure Draw_Group_Header is
      begin
         Guikit.Item_Grid.Draw_Group_Header
           (Rectangles       => Result.Rectangles,
            Text_Commands    => Result.Text,
            Accessibility    => Result.Accessibility,
            Clip_Width       => Layout.Width,
            Clip_Height      => Layout.Height,
            Cell             => Item_Rect,
            Label            => Item.Group_Label,
            Line_Height      => Item_Line);
      end Draw_Group_Header;

      --  The cell's background: the drop target, selection, hover or the
      --  alternate Details row shade, in that order of precedence.
      procedure Draw_Background (Hovered, Drop_Target : Boolean) is
         Kind : constant Guikit.Item_Grid.Background_Kind :=
           (if Drop_Target then Guikit.Item_Grid.Drop_Target
            elsif Item.Selected then Guikit.Item_Grid.Selected
            elsif Hovered then Guikit.Item_Grid.Hovered
            elsif Snapshot.View_Mode = Files.Preference_Types.Details and then Index mod 2 = 0
            then Guikit.Item_Grid.Alternate
            else Guikit.Item_Grid.No_Background);
      begin
         Guikit.Item_Grid.Draw_Item_Background
           (Rectangles      => Result.Rectangles,
            Clip_Width      => Layout.Width,
            Clip_Height     => Layout.Height,
            Cell            => Item_Rect,
            Kind            => Kind,
            Line_Height     => Item_Line,
            --  A row of the details list has the stripe; an icon's block has not.
            Selection_Stripe => Snapshot.View_Mode = Files.Preference_Types.Details);
         --  The keyboard cursor, where it stands apart from the selection:
         --  a one-pixel frame around the item.
         if Snapshot.Cursor_Visible_Index > 0 and then Item.Visible_Index = Snapshot.Cursor_Visible_Index
           and then Item_Rect.Width > 2 and then Item_Rect.Height > 2
         then
            Result.Rectangles.Append
              (Guikit.Draw.Rectangle_Command'(Item_Rect.X, Item_Rect.Y, Item_Rect.Width, 1, Selection_Color));
            Result.Rectangles.Append
              (Guikit.Draw.Rectangle_Command'
                 (Item_Rect.X, Item_Rect.Y + Item_Rect.Height - 1, Item_Rect.Width, 1, Selection_Color));
            Result.Rectangles.Append
              (Guikit.Draw.Rectangle_Command'(Item_Rect.X, Item_Rect.Y, 1, Item_Rect.Height, Selection_Color));
            Result.Rectangles.Append
              (Guikit.Draw.Rectangle_Command'
                 (Item_Rect.X + Item_Rect.Width - 1, Item_Rect.Y, 1, Item_Rect.Height, Selection_Color));
         end if;
      end Draw_Background;

      --  The icon (or thumbnail), with the favorite star (in the middle) and
      --  the color-label dot (bottom-right) over it in every view mode; each
      --  draws only when set, so a bare icon means neither.
      procedure Draw_Icon is
      begin
         if Snapshot.View_Mode = Files.Preference_Types.Details then
            Add_Icon (Item, Item_Rect.Icon_X, Item_Rect.Icon_Y, Item_Rect.Icon_Size);
         else
            Add_Icon
              (Item,
               Item_Rect.Icon_X,
               Item_Rect.Icon_Y,
               Item_Rect.Icon_Size,
               Use_Thumbnail  => Snapshot.View_Mode = Files.Preference_Types.Large_Icons,
               Thumbnail_Room => (if Item_Rect.Width > Item_Line then Item_Rect.Width - Item_Line else 0));
         end if;

         if Item.Is_Favorite then
            Add_Favorite_Star (Item_Rect.Icon_X, Item_Rect.Icon_Y, Item_Rect.Icon_Size);
         end if;

         Guikit.Item_Grid.Draw_Item_Indicators
           (Rectangles    => Result.Rectangles,
            Clip_Width    => Layout.Width,
            Clip_Height   => Layout.Height,
            Cell          => Item_Rect,
            Has_Label     => Item.Label /= Files.Preference_Types.No_Label,
            Label_Color   => Label_Render_Color (Item.Label));
      end Draw_Icon;

      --  How much of the folder the item takes up: a bar along its bottom,
      --  as long as its share.
      procedure Draw_Space is
         Pad    : constant Natural := Details_Column_Padding (Item_Line);
         Height : constant Positive := Integer'Max (2, Item_Line / 8);
         Taken  : constant Long_Long_Integer := Space_Taken (Item);
      begin
         if Snapshot.Space_Shown and then Taken > 0 and then Snapshot.Listing_Total_Bytes > 0
           and then Item_Rect.Width > 2 * Pad and then Item_Rect.Height > Height
         then
            Guikit.Widgets.Draw_Meter
              (Result.Rectangles, Layout.Width, Layout.Height,
               X          => Item_Rect.X + Pad,
               Y          => Item_Rect.Y + Item_Rect.Height - Height,
               Width      => Item_Rect.Width - 2 * Pad,
               Height     => Height,
               Filled_Num => Taken,
               Filled_Den => Snapshot.Listing_Total_Bytes);
         end if;
      end Draw_Space;

      --  A folder's arrow at the left of its Details row, where folders open
      --  in place: pointing right while it is closed, down while it is open.
      procedure Draw_Folder_Arrow is
         Slot : constant Natural := Files.Rendering.Layouts.Folder_Arrow_Width (Item_Line);
         Side : constant Float := Float (Slot) * 0.6;
         Mid_X : constant Float := Float (Item_Rect.Icon_X) - Float (Slot) / 2.0;
         Mid_Y : constant Float := Float (Item_Rect.Icon_Y) + Float (Item_Rect.Icon_Size) / 2.0;
         Color : constant Render_Color := (if Item.Cut_Pending then Disabled_Text_Color else Muted_Text_Color);
      begin
         if not Details
           or else not Snapshot.Folders_Open_In_Place
           or else Item.Kind /= Files.Types.Directory_Item
           or else Item_Rect.Icon_X < Slot
         then
            return;
         end if;
         if Item.Folder_Open then
            Add_Triangle
              (Mid_X - Side / 2.0, Mid_Y - Side / 4.0,
               Mid_X + Side / 2.0, Mid_Y - Side / 4.0,
               Mid_X, Mid_Y + Side / 4.0 * 1.6, Color);
         else
            Add_Triangle
              (Mid_X - Side / 4.0, Mid_Y - Side / 2.0,
               Mid_X - Side / 4.0, Mid_Y + Side / 2.0,
               Mid_X + Side / 4.0 * 1.6, Mid_Y, Color);
         end if;
      end Draw_Folder_Arrow;

      --  The name, or the rename field while the item is being renamed.
      procedure Draw_Name is
         Renaming : constant Boolean := Item.Renaming;
      begin
         Guikit.Item_Grid.Draw_Name_Field
           (Rectangles       => Result.Rectangles,
            Text_Commands    => Result.Text,
            Clip_Width       => Layout.Width,
            Clip_Height      => Layout.Height,
            Cell             => Item_Rect,
            View             => Grid_View (Snapshot.View_Mode),
            Renaming         => Renaming,
            Focused          => Snapshot.Focus = Files.UI_Types.Focus_Rename_Input,
            Dim              => Item.Cut_Pending,
            Text             => (if Renaming then Item.Rename_Value else Displayed_Name (Item)),
            Cursor           => Item.Rename_Cursor,
            Line_Height      => Item_Line,
            Anchor           => Item.Rename_Anchor);
      end Draw_Name;

      --  The folder a search result is in, and where a content search found
      --  something, with the media columns, which the grid knows nothing of: in
      --  their columns of a Details row, and the first two in every view
      --  under the pointer.
      procedure Draw_Found (Hovered : Boolean; Cells : Detail_Column_Texts) is
         Pad : constant Natural := Details_Column_Padding (Item_Line);

         --  Text drawn in Column, Whole said under the pointer.
         procedure Draw_Cell (Column : Detail_Column_Geometry; Text, Whole : UString) is
         begin
            if not Details or else not Column.Visible or else Length (Text) = 0 then
               return;
            end if;
            Add_Text
              (Column.X + Pad, Item_Rect.Text_Y, Column.Width - Natural'Min (Pad, Column.Width),
               Natural'Min (Item_Line, Item_Rect.Height), Text,
               (if Item.Cut_Pending then Disabled_Text_Color else Muted_Text_Color), Fit => True);
            if Hovered then
               Add_Tooltip_Text (Column.X, Item_Rect.Y, Column.Width, Item_Rect.Height, Whole);
            end if;
         end Draw_Cell;
      begin
         for Column in Files.Preference_Types.Media_Detail_Column loop
            Draw_Cell (Columns (Column), Cells (Column), Whole => Cells (Column));
         end loop;
         Draw_Cell (Folder_Column, Item.Folder, Whole => Item.Folder);
         Draw_Cell (Found_Column, Found_Cell_Text (Item.Found), Whole => Found_Text (Item.Found));
         --  Where the columns do not say it, the whole row does.
         if Hovered
           and then not (Details and then Folder_Column.Visible)
           and then not (Details and then Found_Column.Visible)
         then
            Add_Tooltip_Text (Item_Rect.X, Item_Rect.Y, Item_Rect.Width, Item_Rect.Height, Result_Text (Item));
         end if;
      end Draw_Found;

      --  The Details row's columns. The full-date tooltips of the time cells
      --  only for the row under the pointer: only its tooltip can show in
      --  this frame.
      procedure Draw_Details_Columns (Hovered : Boolean; Cells : Detail_Column_Texts) is
      begin
         Guikit.Item_Grid.Draw_Details_Row
           (Rectangles       => Result.Rectangles,
            Text_Commands    => Result.Text,
            Tooltips         => Result.Tooltips,
            Clip_Width       => Layout.Width,
            Clip_Height      => Layout.Height,
            Cell             => Item_Rect,
            Line_Height      => Item_Line,
            Modified         => Cells (Files.Preference_Types.Modified_Column),
            Size             => Cells (Files.Preference_Types.Size_Column),
            Filetype         => Cells (Files.Preference_Types.Filetype_Column),
            Created          => Cells (Files.Preference_Types.Created_Column),
            Permissions      => Cells (Files.Preference_Types.Permissions_Column),
            Modified_Tooltip =>
              (if Hovered and then Item.Modified_Available
               then To_Unbounded_String (Full_Time_Text (Item.Modified_Time))
               else Null_Unbounded_String),
            --  A hidden column has no width, where Draw_Details_Row draws
            --  neither its text nor its tooltip.
            Created_Tooltip  =>
              (if Hovered and then Item.Creation_Available
               then To_Unbounded_String (Full_Time_Text (Item.Creation_Time))
               else Null_Unbounded_String),
            Dim              => Item.Cut_Pending,
            --  The rows alternate in shade: a line under each as well made
            --  the list a spreadsheet.
            Rule             => False);
      end Draw_Details_Columns;

      --  The Details row's cell texts for the columns shown, empty for the
      --  hidden ones and in the icon views.
      function Detail_Cells return Detail_Column_Texts is
         Shown  : Files.Preference_Types.Detail_Column_Visibility renames Snapshot.Detail_Columns_Visible;
         Result : Detail_Column_Texts := [others => Null_Unbounded_String];
      begin
         if not Details then
            return Result;
         end if;
         if Shown (Files.Preference_Types.Modified_Column) then
            Result (Files.Preference_Types.Modified_Column) :=
              Detail_Time_Text (Item.Modified_Available, Item.Modified_Time, Snapshot.Now);
         end if;
         if Shown (Files.Preference_Types.Size_Column) then
            Result (Files.Preference_Types.Size_Column) :=
              Detail_Size_Text (Item, Whole => (if Snapshot.Space_Shown then Snapshot.Listing_Total_Bytes else 0));
         end if;
         if Shown (Files.Preference_Types.Filetype_Column) then
            Result (Files.Preference_Types.Filetype_Column) := Item.Filetype_Detail;
         end if;
         if Shown (Files.Preference_Types.Created_Column) then
            Result (Files.Preference_Types.Created_Column) :=
              Detail_Time_Text (Item.Creation_Available, Item.Creation_Time, Snapshot.Now);
         end if;
         if Shown (Files.Preference_Types.Permissions_Column) then
            Result (Files.Preference_Types.Permissions_Column) := Item.Permissions;
         end if;
         if Shown (Files.Preference_Types.Dimensions_Column) then
            Result (Files.Preference_Types.Dimensions_Column) := Extent_Text (Item.Media.Width, Item.Media.Height);
         end if;
         if Shown (Files.Preference_Types.Length_Column) and then Item.Media.Milliseconds > 0 then
            Result (Files.Preference_Types.Length_Column) :=
              To_Unbounded_String (Play_Time (Item.Media.Milliseconds));
         end if;
         if Shown (Files.Preference_Types.Artist_Column) then
            Result (Files.Preference_Types.Artist_Column) := Item.Media.Artist;
         end if;
         if Shown (Files.Preference_Types.Taken_Column) then
            Result (Files.Preference_Types.Taken_Column) :=
              Detail_Time_Text (Files.Media_Facts.Has_Date (Item.Media), Item.Media.Taken, Snapshot.Now);
         end if;
         return Result;
      end Detail_Cells;

      --  The row's cells and the description that repeats them.
      function Format_Row return Row_Texts_Entry is
         Cells : constant Detail_Column_Texts := Detail_Cells;
      begin
         return
           (Cells       => Cells,
            Description =>
              Item_Accessible_Description
                (Detail_Column_Labels, Cells, Snapshot.Detail_Column_Order, Snapshot.Detail_Columns_Visible,
                 Item, Details));
      end Format_Row;

      --  The item's accessibility node: a table row in Details, else a list
      --  item; focused when it is the primary selection and the keyboard is
      --  on the grid.
      procedure Add_Item_Accessibility (Description : UString) is
      begin
         Add_Accessibility_Node
           ((if Details then Role_Table_Row else Role_List_Item),
            Item_Rect.X,
            Item_Rect.Y,
            Item_Rect.Width,
            Item_Rect.Height,
            Item.Name,
            Description,
            Enabled  => True,
            Selected => Item.Selected,
            Focused  =>
              Snapshot.Focus = Files.UI_Types.Focus_None
              and then not Snapshot.Tree_Keyboard_Active
              and then not Snapshot.Tree_Pick_Active
              and then
                (if Snapshot.Cursor_Visible_Index > 0 then Item.Visible_Index = Snapshot.Cursor_Visible_Index
                 else Item.Selected and then Item.Visible_Index = Snapshot.Primary_Selected_Visible_Index));
      end Add_Item_Accessibility;
   begin
      --  Layout marks off-screen items with Height = 0 (Details rows that
      --  fall outside the scrolled viewport and icon cells past the
      --  bottom). Skip them so we don't pay per-item draw/accessibility
      --  cost for hundreds of invisible rows.
      if Item_Rect.Height = 0 or else Item_Rect.Width = 0 then
         return;
      elsif Item.Is_Group_Header then
         Draw_Group_Header;
         return;
      end if;

      declare
         --  No hover while an overlay (the context menu, Quick Look, a paste
         --  dialog, ...) is open: Has_Hover is then off for the main view,
         --  so the cell under the cursor does not light up under it.
         Hovered   : constant Boolean :=
           Is_Hovered (Item_Rect.X, Item_Rect.Y, Item_Rect.Width, Item_Rect.Height);
         Drop_Target : constant Boolean :=
           Has_Drag
           and then Drag_Item_Index /= 0
           and then Item.Visible_Index /= Drag_Item_Index
           and then Item.Kind = Files.Types.Directory_Item
           and then Hovered;
         --  The Details row's cells, each formatted once for both the row and
         --  its accessibility description, and only for a shown column: the
         --  icon views draw none of them. Formatted once a snapshot build: a
         --  frame redrawn for a pointer move reads them back.
         Texts : constant Row_Text_Maps.Cursor := Row_Texts.Rows.Find (Index);
         Row   : constant Row_Texts_Entry :=
           (if Row_Text_Maps.Has_Element (Texts) then Row_Text_Maps.Element (Texts) else Format_Row);
      begin
         if not Row_Text_Maps.Has_Element (Texts) then
            Row_Texts.Rows.Insert (Index, Row);
         end if;
         Draw_Background (Hovered, Drop_Target);
         Draw_Space;
         Draw_Folder_Arrow;
         Draw_Icon;
         Draw_Name;
         if Details then
            Draw_Details_Columns (Hovered, Row.Cells);
         end if;
         Draw_Found (Hovered, Row.Cells);
         --  What the icon's git mark means; over the row's own words, as the
         --  icon is the smaller place.
         if Hovered then
            Add_Tooltip_Text
              (Item_Rect.Icon_X, Item_Rect.Icon_Y, Item_Rect.Icon_Size, Item_Rect.Icon_Size, Git_Mark_Text (Item.Git));
         end if;
         Add_Item_Accessibility (Row.Description);
      end;
   end Draw_Item;

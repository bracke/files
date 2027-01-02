with Files.Rendering.Layouts.Details;
with Files.Preference_Types;
separate (Files.Rendering.Build_Frame_Commands.Draw_Main_View)
   --  The Details view's column header row: its labels, sort marks, dividers
   --  and accessibility nodes.
   procedure Draw_Details_Header is
      use Files.Rendering.Layouts.Details;
      Header    : constant Details_Header_Layout :=
        Details_Header_Geometry (Snapshot, Layout, Line_Height);
      Content_X : constant Natural := Header.Content.X;
      Header_H  : constant Natural := Header.Height;
      Header_Y  : constant Natural := Header.Content.Y;
      Header_W  : constant Natural := Header.Content.Width;
      --  The label's line at the header field's inset, as the bottom bar's
      --  (Bottom_Content_Y); the text renderer centres the capitals in it.
      Text_Y    : constant Natural := Guikit.Layout.Saturating_Add (Header_Y, Header.Pad);
      Columns   : Detail_Column_Geometry_Array renames Header.Columns;

      --  A label begins where its column's texts in the rows do.
      Item_Line : constant Positive := Item_Line_Height (Line_Height, Snapshot.View_Mode, Snapshot.Icon_Zoom);

      function Cell_X (Column_X : Natural) return Natural is
      begin
         return Guikit.Layout.Saturating_Add (Column_X, Details_Column_Padding (Item_Line));
      end Cell_X;

      function Cell_W (Column_W : Natural) return Natural is
      begin
         return
           (if Column_W > Details_Column_Padding (Item_Line)
            then Column_W - Details_Column_Padding (Item_Line) else 0);
      end Cell_W;

      function Header_Label (Column : Files.Preference_Types.Detail_Column) return String is
      begin
         case Column is
            when Files.Preference_Types.Name_Column =>
               return "details.name";
            when Files.Preference_Types.Modified_Column =>
               return "details.modified";
            when Files.Preference_Types.Size_Column =>
               return "details.size";
            when Files.Preference_Types.Filetype_Column =>
               return "details.filetype";
            when Files.Preference_Types.Created_Column =>
               return "details.created";
            when Files.Preference_Types.Permissions_Column =>
               return "details.permissions";
            when Files.Preference_Types.Dimensions_Column =>
               return "details.dimensions";
            when Files.Preference_Types.Length_Column =>
               return "details.length";
            when Files.Preference_Types.Artist_Column =>
               return "details.artist";
            when Files.Preference_Types.Taken_Column =>
               return "details.taken";
         end case;
      end Header_Label;

      function Header_Text (Column : Files.Preference_Types.Detail_Column) return UString is
         Label : constant String := Files.Localization.Text (Header_Label (Column));
         Sort  : constant Detail_Column_Sort := Detail_Column_Sorts (Column);
      begin
         if Sort.Sortable and then Snapshot.Sort_Field = Sort.Field then
            return To_Unbounded_String (Label & " " & Direction_Text (Snapshot.Sort_Ascending));
         else
            return To_Unbounded_String (Label);
         end if;
      end Header_Text;

      function Header_Description return UString is
         Result : Unbounded_String := Null_Unbounded_String;
      begin
         for Column in Files.Preference_Types.Detail_Column loop
            if Columns (Column).Visible then
               if Length (Result) > 0 then
                  Append (Result, ", ");
               end if;
               Append (Result, Files.Localization.Text (Header_Label (Column)));
            end if;
         end loop;
         return Result;
      end Header_Description;
      --  While a column is dragged to a new place: tint its cell, and draw a
      --  bar at the edge it would be dropped at -- the slot the drop takes
      --  (the release's own Details_Header_Drop_Index), on the side the
      --  column moves towards. No bar when it would stay where it is.
      procedure Draw_Reorder_Feedback is
         use type Files.Preference_Types.Detail_Column;
         Dragged : constant Files.Preference_Types.Detail_Column := Pointer.Reorder_Column;
         Drop    : Natural;
         From    : Natural := 0;
         Bar_W   : constant Positive := Natural'Max (1, Guikit.Layout.Scaled (3, Line_Height));
      begin
         if not Pointer.Reordering or else not Columns (Dragged).Visible then
            return;
         end if;
         Add_Rect (Columns (Dragged).X, Header_Y, Columns (Dragged).Width, Header_H, Hover_Color);
         --  Only over the header band, as the release's drop takes effect.
         if Hover_Y < Header_Y or else Hover_Y >= Guikit.Layout.Saturating_Add (Header_Y, Header_H)
           or else Hover_X < Content_X or else Hover_X >= Guikit.Layout.Saturating_Add (Content_X, Header_W)
         then
            return;
         end if;
         Drop := Reorder_Drop_Slot (Snapshot, Header, Hover_X);
         for Slot in Snapshot.Detail_Column_Order'Range loop
            if Snapshot.Detail_Column_Order (Slot) = Dragged then
               From := Slot;
            end if;
         end loop;
         --  The visible column nearest the target slot, towards the drag.
         declare
            Target : Files.Preference_Types.Detail_Column := Files.Preference_Types.Name_Column;
            Found  : Boolean := False;
         begin
            if Drop = From then
               return;
            elsif Drop < From then
               for Slot in Drop .. Snapshot.Detail_Column_Order'Last loop
                  Target := Snapshot.Detail_Column_Order (Slot);
                  Found := Columns (Target).Visible and then Target /= Files.Preference_Types.Name_Column;
                  exit when Found;
               end loop;
            else
               for Slot in reverse Snapshot.Detail_Column_Order'First .. Drop loop
                  Target := Snapshot.Detail_Column_Order (Slot);
                  Found := Columns (Target).Visible;
                  exit when Found;
               end loop;
            end if;
            if not Found or else Target = Dragged then
               return;
            end if;
            declare
               Edge : constant Natural :=
                 (if Drop < From then Column_Separator_X (Columns (Target).X, Line_Height)
                  else Guikit.Layout.Saturating_Add (Columns (Target).X, Columns (Target).Width));
            begin
               Add_Rect (Edge - Natural'Min (Edge, Bar_W / 2), Header_Y, Bar_W, Header_H, Selection_Color);
            end;
         end;
      end Draw_Reorder_Feedback;

      --  The heading of a column only search results have.
      procedure Draw_Result_Column (Column : Detail_Column_Geometry; Heading : String) is
      begin
         if Column.Visible then
            Add_Text
              (Cell_X (Column.X), Text_Y, Cell_W (Column.Width), Line_Height,
               To_Unbounded_String (Files.Localization.Text (Heading)), Muted_Text_Color, Fit => True);
            Add_Rect (Column_Separator_X (Column.X, Line_Height), Header_Y, 1, Header_H, Border_Color);
         end if;
      end Draw_Result_Column;
   begin
      Add_Rect (Content_X, Header_Y, Header_W, Header_H, Pane_Color);
      Add_Border (Content_X, Header_Y, Header_W, Header_H, Border_Color);
      for Column in Files.Preference_Types.Detail_Column loop
         if Columns (Column).Visible then
            Add_Text
              (Cell_X (Columns (Column).X),
               Text_Y,
               Cell_W (Columns (Column).Width),
               Line_Height,
               Header_Text (Column),
               Muted_Text_Color,
               Fit => True);
         end if;
      end loop;
      Draw_Result_Column (Header.Folder, "details.folder");
      Draw_Result_Column (Header.Found, "details.found");
      Add_Accessibility_Node
        (Role_Table_Row,
         Content_X,
         Header_Y,
         Header_W,
         Header_H,
         To_Unbounded_String (Files.Localization.Text ("details.header")),
         Header_Description);
      --  Each sortable cell on its own, so a screen reader can reach a
      --  column and activate it to sort, as a click on it does.
      for Column in Files.Preference_Types.Detail_Column loop
         if Columns (Column).Visible and then Detail_Column_Sorts (Column).Sortable then
            Add_Accessibility_Node
              (Role_Button,
               Columns (Column).X,
               Header_Y,
               Columns (Column).Width,
               Header_H,
               Header_Text (Column));
         end if;
      end loop;

      if Header_H > 0 then
         declare
            --  The accent rule is this tall.
            Rule_H : constant Natural := Natural'Min (Guikit.Layout.Scaled (2, Line_Height), Header_H);
         begin
            for Column in Files.Preference_Types.Optional_Detail_Column loop
               if Columns (Column).Visible then
                  Add_Rect (Column_Separator_X (Columns (Column).X, Line_Height), Header_Y, 1, Header_H, Border_Color);
               end if;
            end loop;
            Add_Rect
              (Content_X,
               Guikit.Layout.Saturating_Add (Header_Y, Header_H - Rule_H),
               Header_W,
               Rule_H,
               Selection_Color);
         end;
         Draw_Reorder_Feedback;
      end if;
   end Draw_Details_Header;

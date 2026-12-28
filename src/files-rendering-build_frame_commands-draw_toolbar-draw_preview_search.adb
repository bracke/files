with Ada.Strings.Fixed;
with Files.Rendering.Layouts.Dialogs;
with Files.UI_Types;
with Guikit.Text_Fields;
separate (Files.Rendering.Build_Frame_Commands.Draw_Toolbar)
   --  The field that searches a text preview, as the filter field looks, with
   --  the match shown and how many there are at its end.
   procedure Draw_Preview_Search is
      Look     : Quick_Look_Snapshot renames Snapshot.Quick_Look;
      Region   : constant Field_Text_Region :=
        Files.Rendering.Layouts.Dialogs.Preview_Search_Region (Layout.Width, Line_Height);
      Focused  : constant Boolean := Snapshot.Focus = Files.UI_Types.Focus_Preview_Search;
      Raw      : constant String := To_String (Look.Search_Text);
      View     : constant Guikit.Text_Fields.View :=
        (if Focused
         then Field_View (Raw, Snapshot.Text_Cursor_Position, Region.Width, Line_Height)
         else (others => <>));

      function Image (Value : Natural) return String is
        (Ada.Strings.Fixed.Trim (Natural'Image (Value), Ada.Strings.Both));
   begin
      if Region.Field_Width = 0 then
         return;
      end if;
      Add_Input_Field (Region.Field_X, Toolbar_Input_Y, Region.Field_Width, Toolbar_Input_H);
      Add_Text
        (Region.X, Toolbar_Input_Text_Y, Region.Width, Toolbar_Input_Text_H,
         (if Raw = "" then Localized ("filter.placeholder")
          else To_Unbounded_String (Raw (Raw'First + View.Skip_Bytes .. Raw'Last))),
         (if Raw = "" then Muted_Text_Color else Text_Color),
         --  Unfitted under a bidi cut, as the path field's text.
         Fit         => Raw = "" or else View.Cut_Columns = Guikit.Draw.Auto_Cut,
         Cut_Columns => (if Raw = "" then Guikit.Draw.Auto_Cut else View.Cut_Columns));
      if Raw /= "" then
         declare
            Count  : constant String := Image (Look.Current_Match) & "/" & Image (Natural (Look.Matches.Length));
            Room   : constant Natural := Files.Rendering.Layouts.Dialogs.Match_Count_Width (Line_Height);
            Text_W : constant Natural :=
              Natural'Min (Room, Count'Length * Guikit.Layout.Caret_Advance_Width (Line_Height));
         begin
            Add_Text
              (Region.X + Region.Width + Room - Text_W, Toolbar_Input_Text_Y, Text_W, Toolbar_Input_Text_H,
               To_Unbounded_String (Count), Muted_Text_Color, Fit => True);
         end;
      end if;
      Draw_Field_State (Region, Focused, Valid => True, Caret_X => View.Caret_X);
   end Draw_Preview_Search;

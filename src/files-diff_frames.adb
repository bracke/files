with Guikit.Layout;
with Guikit.Utf8;
with Guikit.Widgets;

with Files.Localization;

package body Files.Diff_Frames is

   use Ada.Strings.Unbounded;
   use Files.Diffing;

   package DV renames Guikit.Diff_View;

   function "+" (Value : String) return Unbounded_String renames To_Unbounded_String;

   function Localized (Key : String) return String is (Files.Localization.Text (Key));

   --  Key's message with one or two named values filled in.
   function Filled (Key, Name, Value : String) return String is
     (Files.Localization.Text (Key, Files.Localization.Argument_List'[1 => (+Name, +Value)]));

   function Filled (Key, Name_1, Value_1, Name_2, Value_2 : String) return String is
     (Files.Localization.Text
        (Key, Files.Localization.Argument_List'[(+Name_1, +Value_1), (+Name_2, +Value_2)]));

   --  A path's last part: the file's name.
   function Name_Of (Path : String) return String is
   begin
      for Index in reverse Path'Range loop
         if (Path (Index) = '/' or else Path (Index) = '\') and then Index < Path'Last then
            return Path (Index + 1 .. Path'Last);
         end if;
      end loop;
      return Path;
   end Name_Of;

   --  The names the two columns are headed with: the files' names, or
   --  their whole paths when the names are the same.
   function Shown_Name (View : State; Which : Side) return String is
      Left  : constant String := To_String (View.Paths (Left_Side));
      Right : constant String := To_String (View.Paths (Right_Side));
      Path  : constant String := (if Which = Left_Side then Left else Right);
   begin
      return (if Name_Of (Left) = Name_Of (Right) then Path else Name_Of (Path));
   end Shown_Name;

   function Problem_Text (Status : Read_Status; Path : String) return String is
     (case Status is
         when Read_As_Text => "",
         when Unreadable   => Filled ("diff.error.unreadable", "name", Name_Of (Path)),
         when Too_Large    => Filled ("diff.error.too_large", "name", Name_Of (Path)),
         when Not_Text     => Filled ("diff.error.not_text", "name", Name_Of (Path)));

   function Open (Left : String; Right : String) return State is
      --  Taken before the texts are read: a change made meanwhile is seen.
      Revisions  : constant Side_Texts :=
        [Left_Side  => To_Unbounded_String (Revision_Of (Left)),
         Right_Side => To_Unbounded_String (Revision_Of (Right))];
      Result     : State;
      Left_Text  : Unbounded_String;
      Right_Text : Unbounded_String;
      Left_Read  : constant Read_Status := Read (Left, Left_Text);
      Right_Read : constant Read_Status := Read (Right, Right_Text);
   begin
      Result.Paths := [Left_Side => To_Unbounded_String (Left), Right_Side => To_Unbounded_String (Right)];
      Result.Revisions := Revisions;
      if Left_Read /= Read_As_Text then
         Result.Problem := To_Unbounded_String (Problem_Text (Left_Read, Left));
      elsif Right_Read /= Read_As_Text then
         Result.Problem := To_Unbounded_String (Problem_Text (Right_Read, Right));
      else
         Set_Texts (Result.Doc, To_String (Left_Text), To_String (Right_Text));
         Result.Current_Change := (if Result.Doc.Changes.Is_Empty then 0 else 1);
      end if;
      return Result;
   end Open;

   function Label (View : State; Which : Button) return String is
     (Localized
        (case Which is
            when Previous_Button   => "diff.previous",
            when Next_Button       => "diff.next",
            when Undo_Button       => "diff.undo",
            when Save_Button       => "diff.save",
            when Whitespace_Button =>
              (if View.Doc.Ignore_Whitespace then "diff.whitespace.ignored" else "diff.whitespace.compared")));

   function Unsaved (View : State) return Boolean is (for some Flag of View.Doc.Modified => Flag);

   function Enabled (View : State; Which : Button) return Boolean is
     (case Which is
         when Previous_Button => View.Current_Change > 1,
         when Next_Button     => View.Current_Change < Natural (View.Doc.Changes.Length),
         when Undo_Button     => not View.Doc.History.Is_Empty,
         when Save_Button     => Unsaved (View),
         when Whitespace_Button => Length (View.Problem) = 0);

   function Layout_Of
     (View        : State;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Frame_Layout
   is
      Padding : constant Natural := Line_Height / 4;
      Result  : Frame_Layout;
      X       : Natural := Padding;
   begin
      Result.Width := Width;
      Result.Height := Height;
      Result.Line_Height := Line_Height;
      Result.Bar_Height := Guikit.Layout.Button_Height (Line_Height) + 2 * Padding;
      for Which in Button loop
         declare
            Wide : constant Natural := Guikit.Layout.Button_Width (Label (View, Which), Line_Height);
         begin
            Result.Buttons (Which) := (X, Padding, Wide, Guikit.Layout.Button_Height (Line_Height));
            X := X + Wide + Padding;
         end;
      end loop;
      Result.Names_Y := Result.Bar_Height;
      Result.Status_Y := (if Height > Line_Height + Padding then Height - Line_Height - Padding else 0);
      declare
         Top : constant Natural := Result.Names_Y + Line_Height + Padding;
      begin
         Result.View :=
           DV.Layout_Of
             (0, Top, Width, (if Result.Status_Y > Top then Result.Status_Y - Top else 0),
              Natural (View.Doc.Lines (Left_Side).Length), Natural (View.Doc.Lines (Right_Side).Length),
              Line_Height);
      end;
      return Result;
   end Layout_Of;

   function Inside (Area : Box; X, Y : Integer) return Boolean is
     (X >= Area.X and then X < Area.X + Area.Width and then Y >= Area.Y and then Y < Area.Y + Area.Height);

   function Status_Text (View : State) return String is
      Count : constant Natural := Natural (View.Doc.Changes.Length);

      function Image (Value : Natural) return String is
         Raw : constant String := Value'Image;
      begin
         return Raw (Raw'First + 1 .. Raw'Last);
      end Image;
   begin
      if Length (View.Message) > 0 then
         return To_String (View.Message);
      elsif Length (View.Problem) > 0 then
         return "";
      elsif Count = 0 then
         return Localized
           ((if Same_Text (View.Doc) then "diff.status.identical" else "diff.status.whitespace_only"));
      else
         return Filled ("diff.status.change", "index", Image (View.Current_Change), "count", Image (Count));
      end if;
   end Status_Text;

   procedure Build
     (View       : State;
      Layout     : Frame_Layout;
      Hover_X    : Integer;
      Hover_Y    : Integer;
      Rectangles : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles  : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Text       : in out Guikit.Draw.Text_Command_Vectors.Vector)
   is
      use Guikit.Draw;
      LH      : constant Positive := Layout.Line_Height;
      Cell    : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Padding : constant Natural := LH / 4;

      procedure Write
        (X, Y, Width : Natural;
         Content     : String;
         Color       : Render_Color := Text_Color) is
      begin
         if Width >= Cell and then Content /= "" then
            Text.Append
              (Text_Command'
                 (X      => X,
                  Y      => Y,
                  Width  => Width,
                  Height => LH,
                  Text   => To_Unbounded_String (Guikit.Utf8.Fit_With_Ellipsis (Content, Width / Cell)),
                  Color  => Color,
                  others => <>));
         end if;
      end Write;

      function Left_Line (Index : Positive) return String is (Line (View.Doc, Left_Side, Index));
      function Right_Line (Index : Positive) return String is (Line (View.Doc, Right_Side, Index));

      function Heading (Which : Side) return String is
        (Shown_Name (View, Which) & (if View.Doc.Modified (Which) then " *" else ""));
   begin
      Rectangles.Append (Rectangle_Command'(0, 0, Layout.Width, Layout.Bar_Height, Toolbar_Color));
      Rectangles.Append
        (Rectangle_Command'(0, (if Layout.Bar_Height > 0 then Layout.Bar_Height - 1 else 0), Layout.Width, 1,
                            Border_Color));
      for Which in Button loop
         declare
            Area   : constant Box := Layout.Buttons (Which);
            Active : constant Boolean := Enabled (View, Which);
         begin
            Guikit.Widgets.Draw_Button
              (Rectangles, Text, Layout.Width, Layout.Height,
               X           => Area.X,
               Y           => Area.Y,
               Room_Width  => Area.Width,
               Room_Height => Area.Height,
               Label       => To_Unbounded_String (Label (View, Which)),
               Line_Height => LH,
               Hovered     => Inside (Area, Hover_X, Hover_Y),
               Enabled     => Active);
         end;
      end loop;

      if Length (View.Problem) > 0 then
         Write (Cell, Layout.Names_Y + 2 * LH,
                (if Layout.Width > 2 * Cell then Layout.Width - 2 * Cell else 0),
                To_String (View.Problem), Error_Text_Color);
         return;
      end if;

      Write (Layout.View.Left_X + Cell / 2, Layout.Names_Y + Padding / 2,
             (if Layout.View.Side_Width > Cell then Layout.View.Side_Width - Cell else 0),
             Heading (Left_Side), Muted_Text_Color);
      Write (Layout.View.Right_X + Cell / 2, Layout.Names_Y + Padding / 2,
             (if Layout.View.Side_Width > Cell then Layout.View.Side_Width - Cell else 0),
             Heading (Right_Side), Muted_Text_Color);
      Rectangles.Append
        (Rectangle_Command'(0, (if Layout.View.Y > 0 then Layout.View.Y - 1 else 0), Layout.Width, 1,
                            Border_Color));

      DV.Draw
        (Rectangles, Triangles, Text, Layout.Width, Layout.Height, Layout.View, View.Doc.Rows,
         Left_Line'Access, Right_Line'Access,
         Scroll         => View.Scroll,
         Column_Scroll  => View.Column_Scroll,
         Current_Change => View.Current_Change,
         Line_Height    => LH);

      if Layout.Status_Y > 0 then
         Rectangles.Append
           (Rectangle_Command'(0, Layout.Status_Y - Padding / 2, Layout.Width,
                               Layout.Height - (Layout.Status_Y - Padding / 2), Toolbar_Color));
         Write (Cell, Layout.Status_Y, (if Layout.Width > 2 * Cell then Layout.Width - 2 * Cell else 0),
                Status_Text (View), (if View.Message_Failed then Error_Text_Color else Text_Color));
      end if;
   end Build;

   procedure Quiet (View : in out State) is
   begin
      View.Message := Null_Unbounded_String;
      View.Message_Failed := False;
      View.Armed := False;
      View.Overwrite := [others => False];
   end Quiet;

   procedure Clamp (View : in out State; Layout : Frame_Layout) is
   begin
      View.Scroll := Natural'Min (View.Scroll, DV.Max_Scroll (Natural (View.Doc.Rows.Length), Layout.View));
      View.Current_Change := Natural'Min (View.Current_Change, Natural (View.Doc.Changes.Length));
      if View.Current_Change = 0 and then not View.Doc.Changes.Is_Empty then
         View.Current_Change := 1;
      end if;
   end Clamp;

   procedure Show_Current (View : in out State; Layout : Frame_Layout) is
      Row   : constant Natural := DV.First_Row_Of (View.Doc.Rows, View.Current_Change);
      Count : constant Natural := Natural (View.Doc.Rows.Length);
   begin
      if Row = 0 then
         return;
      end if;
      --  Unless the change's first row is already on screen, bring it to a
      --  few rows below the top.
      if Row <= View.Scroll or else Row > View.Scroll + Layout.View.Rows_Shown then
         View.Scroll :=
           Natural'Min (DV.Max_Scroll (Count, Layout.View), (if Row > 3 then Row - 3 else 0));
      end if;
   end Show_Current;

   procedure Go
     (View    : in out State;
      Layout  : Frame_Layout;
      Forward : Boolean) is
   begin
      Quiet (View);
      View.Current_Change := Neighbour (View.Doc, View.Current_Change, Forward);
      Show_Current (View, Layout);
   end Go;

   procedure Copy
     (View   : in out State;
      Layout : Frame_Layout;
      Change : Natural;
      To     : Files.Diffing.Side) is
   begin
      Quiet (View);
      if Change = 0 or else Change > Natural (View.Doc.Changes.Length) then
         return;
      end if;
      Copy_Change (View.Doc, Change, To);
      --  The change is gone: the one after it has taken its number.
      View.Current_Change := Change;
      Clamp (View, Layout);
   end Copy;

   procedure Undo (View : in out State; Layout : Frame_Layout) is
   begin
      Quiet (View);
      if Files.Diffing.Undo (View.Doc) then
         Clamp (View, Layout);
         Show_Current (View, Layout);
      end if;
   end Undo;

   procedure Toggle_Whitespace (View : in out State; Layout : Frame_Layout) is
   begin
      Quiet (View);
      Files.Diffing.Set_Ignore_Whitespace (View.Doc, not View.Doc.Ignore_Whitespace);
      Clamp (View, Layout);
      Show_Current (View, Layout);
   end Toggle_Whitespace;

   procedure Save (View : in out State) is
      Overwrite : constant Side_Flags := View.Overwrite;
      Failed    : Unbounded_String;
      Changed   : Unbounded_String;
      Named     : Side_Flags := [others => False];
      Wrote     : Boolean := False;
   begin
      Quiet (View);
      for Which in Side loop
         if View.Doc.Modified (Which) then
            if not Overwrite (Which)
              and then Revision_Of (To_String (View.Paths (Which))) /= To_String (View.Revisions (Which))
            then
               --  One file is named at a time, and only the one named is
               --  written over by the next save.
               if Length (Changed) = 0 then
                  Named (Which) := True;
                  Changed := To_Unbounded_String (Name_Of (To_String (View.Paths (Which))));
               end if;
            elsif Files.Diffing.Save (To_String (View.Paths (Which)), Text_Of (View.Doc, Which)) then
               Mark_Saved (View.Doc, Which);
               View.Revisions (Which) := To_Unbounded_String (Revision_Of (To_String (View.Paths (Which))));
               Wrote := True;
            elsif Length (Failed) = 0 then
               Failed := To_Unbounded_String (Name_Of (To_String (View.Paths (Which))));
            end if;
         end if;
      end loop;
      if Length (Failed) > 0 then
         View.Message :=
           To_Unbounded_String
             (Filled ("diff.status.save_failed", "name", To_String (Failed)));
         View.Message_Failed := True;
      elsif Length (Changed) > 0 then
         View.Message := To_Unbounded_String (Filled ("diff.status.changed", "name", To_String (Changed)));
         View.Message_Failed := True;
         View.Overwrite := Named;
      elsif Wrote then
         View.Message := To_Unbounded_String (Localized ("diff.status.saved"));
      end if;
   end Save;

   procedure Scroll_By
     (View    : in out State;
      Layout  : Frame_Layout;
      Rows    : Integer;
      Columns : Integer := 0)
   is
      Limit : constant Natural := DV.Max_Scroll (Natural (View.Doc.Rows.Length), Layout.View);
   begin
      View.Scroll := Natural (Integer'Max (0, Integer'Min (Limit, View.Scroll + Rows)));
      View.Column_Scroll := Natural (Integer'Max (0, Integer'Min (2000, View.Column_Scroll + Columns)));
   end Scroll_By;

   procedure Click
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer) is
   begin
      for Which in Button loop
         if Inside (Layout.Buttons (Which), X, Y) then
            if Enabled (View, Which) then
               case Which is
                  when Previous_Button => Go (View, Layout, Forward => False);
                  when Next_Button     => Go (View, Layout, Forward => True);
                  when Undo_Button     => Undo (View, Layout);
                  when Save_Button     => Save (View);
                  when Whitespace_Button => Toggle_Whitespace (View, Layout);
               end case;
            end if;
            return;
         end if;
      end loop;
      if Length (View.Problem) > 0 or else X < 0 or else Y < 0 then
         return;
      end if;
      if X >= Layout.View.Bar_X and then X < Layout.View.Bar_X + Layout.View.Bar_Width
        and then Y >= Layout.View.Y
        and then Y < Layout.View.Y + Layout.View.Rows_Shown * Layout.Line_Height
      then
         declare
            Thumb : constant Guikit.Layout.Scrollbar_Thumb :=
              DV.Thumb_Of (Natural (View.Doc.Rows.Length), Layout.View, View.Scroll, Layout.Line_Height);
            Along : constant Natural := Y - Layout.View.Y;
         begin
            if Thumb.Length in 0 | Layout.View.Rows_Shown * Layout.Line_Height then
               null;  --  no bar, or no room to move its thumb
            elsif Along < Thumb.Offset then
               Scroll_By (View, Layout, -Layout.View.Rows_Shown);
            elsif Along >= Thumb.Offset + Thumb.Length then
               Scroll_By (View, Layout, Layout.View.Rows_Shown);
            else
               View.Dragging := True;
               View.Drag_Grip := Along - Thumb.Offset;
            end if;
         end;
         return;
      end if;
      declare
         Found : constant DV.Hit :=
           DV.Hit_Test (Layout.View, View.Doc.Rows, View.Scroll, X, Y, Layout.Line_Height);
      begin
         case Found.Kind is
            when DV.No_Hit =>
               null;
            when DV.Row_Hit =>
               if Found.Change > 0 then
                  Quiet (View);
                  View.Current_Change := Found.Change;
               end if;
            when DV.Copy_To_Right_Hit =>
               Copy (View, Layout, Found.Change, Right_Side);
            when DV.Copy_To_Left_Hit =>
               Copy (View, Layout, Found.Change, Left_Side);
         end case;
      end;
   end Click;

   procedure Drag_To
     (View   : in out State;
      Layout : Frame_Layout;
      Y      : Integer)
   is
      Count  : constant Natural := Natural (View.Doc.Rows.Length);
      Wanted : constant Integer := Y - Layout.View.Y - View.Drag_Grip;
   begin
      --  In a long text one pixel is several rows: a thumb already there
      --  keeps the row it is at.
      if View.Dragging
        and then DV.Thumb_Of (Count, Layout.View, View.Scroll, Layout.Line_Height).Offset /= Wanted
      then
         View.Scroll := DV.Scroll_At (Count, Layout.View, Wanted, Layout.Line_Height);
      end if;
   end Drag_To;

   procedure End_Drag (View : in out State) is
   begin
      View.Dragging := False;
   end End_Drag;

   function Close_Requested (View : in out State) return Boolean is
   begin
      if not Unsaved (View) or else View.Armed then
         return True;
      end if;
      View.Armed := True;
      View.Overwrite := [others => False];
      View.Message := To_Unbounded_String (Localized ("diff.status.unsaved"));
      View.Message_Failed := True;
      return False;
   end Close_Requested;

   function Title (View : State) return String is
     (Filled
        ("diff.title",
         "left", Name_Of (To_String (View.Paths (Left_Side))),
         "right", Name_Of (To_String (View.Paths (Right_Side)))));

end Files.Diff_Frames;

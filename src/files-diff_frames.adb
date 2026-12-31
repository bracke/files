with Guikit.Bidi;
with Guikit.Display_Text;
with Guikit.Glyph_Icons;
with Guikit.Layout;
with Guikit.Row_Form;
with Guikit.Utf8;
with Guikit.Widgets;

with Files.Commands;
with Files.Commands.Context_Menus;
with Files.Localization;
with Guikit.Regexp_Builder;
with Files.Regexp_Forms;
with Files.Regexp_Search;
with Files.Rendering.Hit;
with Files.Rendering.Layouts;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Layouts.Menus;
with Files.UI_Types;

package body Files.Diff_Frames is

   use Ada.Strings.Unbounded;
   use Files.Diffing;

   package DV renames Guikit.Diff_View;
   package TP renames Guikit.Text_Preview;
   package Menus renames Files.Rendering.Layouts.Menus;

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

   --  A button's tooltip: its name and its key.
   function Tooltip (View : State; Which : Button) return String is
      use Guikit.Input;
      Key : constant Files.Commands.Shortcut :=
        (case Which is
            when Previous_Button   => (True, Key_P, No_Modifiers),
            when Next_Button       => (True, Key_N, No_Modifiers),
            when Undo_Button       => (True, Key_Z, [Control_Key => True, others => False]),
            when Save_Button       => (True, Key_S, [Control_Key => True, others => False]),
            when Whitespace_Button => (True, Key_W, No_Modifiers));
   begin
      return Label (View, Which) & " (" & Files.Commands.Shortcut_Display_Text (Key) & ")";
   end Tooltip;

   Glyph : constant array (Button) of Guikit.Glyph_Icons.Glyph_Kind :=
     [Previous_Button   => Guikit.Glyph_Icons.Parent,
      Next_Button       => Guikit.Glyph_Icons.Down,
      Undo_Button       => Guikit.Glyph_Icons.Undo,
      Save_Button       => Guikit.Glyph_Icons.Save,
      Whitespace_Button => Guikit.Glyph_Icons.Whitespace];

   --  The buttons that begin a group in the toolbar, a divider before them.
   function Begins_Group (Which : Button) return Boolean is (Which in Undo_Button | Whitespace_Button);

   function Ends_Group (Which : Button) return Boolean is
     (Which /= Button'Last and then Begins_Group (Button'Succ (Which)));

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
      Padding  : constant Natural := Line_Height / 4;
      Result   : Frame_Layout;
      Button_W : constant Natural := Guikit.Layout.Calculate_Toolbar_Layout (Width, Line_Height).Button_Width;
      Box_Y    : constant Natural := Guikit.Layout.Toolbar_Input_Y (Line_Height);
      Box_H    : constant Natural := Guikit.Layout.Toolbar_Input_Height (Line_Height);
      --  Where a preview's window has its search field.
      Field    : constant Files.Rendering.Layouts.Field_Text_Region :=
        (if Length (View.Problem) > 0 then (others => <>)
         else Files.Rendering.Layouts.Dialogs.Preview_Search_Region (Width, Line_Height));
      Room     : constant Natural := (if Field.Field_Width > 0 then Field.Field_X else Width);
      X        : Natural := 0;
   begin
      Result.Width := Width;
      Result.Height := Height;
      Result.Line_Height := Line_Height;
      Result.Bar_Height := Files.Rendering.Layouts.Toolbar_Height (Line_Height);
      for Which in Button loop
         exit when Room - X < Button_W;
         Result.Buttons (Which) := (X, Box_Y, Button_W, Box_H);
         X := X + Button_W;
      end loop;
      if Field.Field_Width > 0 then
         Result.Search := (Field.Field_X, Box_Y, Field.Field_Width, Box_H);
         Result.Search_X := Field.X;
         Result.Search_W := Field.Width;
         Result.Count_W := Files.Rendering.Layouts.Dialogs.Match_Count_Width (Line_Height);
         declare
            Places : constant Files.Rendering.Layouts.Dialogs.Pattern_Button_Boxes :=
              Files.Rendering.Layouts.Dialogs.Preview_Pattern_Buttons (Width, Line_Height);
         begin
            for Which in Places'Range loop
               Result.Patterns (Which) :=
                 (Places (Which).X, Places (Which).Y, Places (Which).Width, Places (Which).Height);
            end loop;
         end;
      end if;
      if View.Helper.Open then
         declare
            Region : constant Guikit.Layout.Settings_Pane_Layout :=
              Files.Rendering.Layouts.Regexp_Helper_Region
                ((Width => Width, Height => Height, others => <>), Line_Height);
         begin
            Result.Helper := (Region.X, Region.Y, Region.Width, Region.Height);
         end;
      end if;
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

   --  The menu, a preview's: Copy and Select All; not shown when closed.
   function Menu_Of (View : State; Layout : Frame_Layout) return Menus.Context_Menu_Layout is
     (if View.Menu_Open
      then Menus.Context_Menu_Of
             (Files.Commands.Context_Menus.Context_Menu_Rows_For
                (Files.UI_Types.Context_Menu_Preview, Listed_Elsewhere => False),
              View.Menu_X, View.Menu_Y, Layout.Width, Layout.Height, Layout.Line_Height)
      else (others => <>));

   --  Whether a row of the menu can be chosen.
   function Can_Run (View : State; Command : Files.Commands.Command_Id) return Boolean is
     (case Command is
         when Files.Commands.Copy_Selected_Items_Command => Has_Selection (View),
         when Files.Commands.Select_All_Command          =>
           Length (View.Problem) = 0 and then not View.Doc.Lines (View.Menu_Side).Is_Empty,
         when others                                     => False);

   --  The menu over all else, its rows drawn as every menu's are.
   procedure Draw_Menu (View : State; Layout : Frame_Layout; Pointer : Pointer_State; Drawn : in out Frame) is
      LH      : constant Positive := Layout.Line_Height;
      Cell    : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Menu    : constant Menus.Context_Menu_Layout := Menu_Of (View, Layout);
      Padding : constant Natural := Files.Rendering.Layouts.Field_Padding (LH);
   begin
      if not Menu.Visible then
         return;
      end if;
      Guikit.Widgets.Draw_Drop_Shadow
        (Drawn.Overlay_Rectangles, Layout.Width, Layout.Height, Menu.X, Menu.Y, Menu.Width, Menu.Height, LH);
      Guikit.Widgets.Draw_Menu_Panel
        (Drawn.Overlay_Rectangles, Layout.Width, Layout.Height, Menu.X, Menu.Y, Menu.Width, Menu.Height);
      for Row in 1 .. Menu.Row_Count loop
         declare
            Command : constant Files.Commands.Command_Id := Menu.Rows (Row).Command;
            Area    : constant Box :=
              (Menus.Context_Menu_Row_Left (Menu, Row), Menus.Context_Menu_Row_Top (Menu, Row),
               Menus.Context_Menu_Row_Width (Menu, Row), Menu.Row_Height);
            Active  : constant Boolean := Can_Run (View, Command);
            Hovered : constant Boolean := Active and then Inside (Area, Pointer.X, Pointer.Y);
            Inner   : constant Natural := Integer'Max (0, Area.Width - 2 * Padding);
            Name    : constant String := Localized (Files.Commands.Name_Key (Command));
            Keys    : constant String :=
              Files.Commands.Shortcut_Display_Text (Files.Commands.Shortcut_For (Command));
            Keys_W  : constant Natural :=
              (if (Guikit.Utf8.Display_Units (Keys) + 4) * Cell <= Inner
               then Guikit.Utf8.Display_Units (Keys) * Cell else 0);
            Label_W : constant Natural := (if Keys_W > 0 then Inner - Keys_W - 2 * Cell else Inner);
            Label   : constant String := Guikit.Utf8.Fit_With_Ellipsis (Name, Label_W / Cell);
         begin
            Guikit.Widgets.Draw_Menu_Row
              (Drawn.Overlay_Rectangles, Drawn.Overlay_Text, Layout.Width, Layout.Height,
               Row_X           => Area.X,
               Row_Y           => Area.Y,
               Row_Width       => Area.Width,
               Row_Height      => Area.Height,
               Is_Separator    => False,
               Separator_X     => 0,
               Separator_Y     => 0,
               Separator_Width => 0,
               Highlight       => Row = View.Menu_Row or else Hovered,
               Pressed         => Hovered and then Inside (Area, Pointer.Press_X, Pointer.Press_Y),
               Enabled         => Active,
               Label_X         => Area.X + Padding,
               Label_Y         => Area.Y + (Area.Height - LH) / 2,
               Label_Width     => Label_W,
               Label_Height    => LH,
               Label_Text      => +Label,
               Label_Truncated => Label /= Name,
               Shortcut_X      => Area.X + Padding + Inner - Keys_W,
               Shortcut_Width  => Keys_W,
               Shortcut_Text   => +(if Keys_W > 0 then Keys else ""));
         end;
      end loop;
   end Draw_Menu;

   procedure Build
     (View    : in out State;
      Layout  : Frame_Layout;
      Pointer : Pointer_State;
      Drawn   : in out Frame)
   is
      use Guikit.Draw;
      LH      : constant Positive := Layout.Line_Height;
      Cell    : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Padding : constant Natural := LH / 4;

      function Hovered (Area : Box) return Boolean is
        (not View.Menu_Open and then not View.Helper.Open and then Inside (Area, Pointer.X, Pointer.Y));
      function Pressed (Area : Box) return Boolean is
        (Hovered (Area) and then Inside (Area, Pointer.Press_X, Pointer.Press_Y));

      procedure Write
        (X, Y, Width : Natural;
         Content     : String;
         Color       : Render_Color := Text_Color) is
      begin
         if Width >= Cell and then Content /= "" then
            Drawn.Text.Append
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

      Rectangles : Rectangle_Command_Vectors.Vector renames Drawn.Rectangles;

      function Left_Line (Index : Positive) return String is (Line (View.Doc, Left_Side, Index));
      function Right_Line (Index : Positive) return String is (Line (View.Doc, Right_Side, Index));

      function Heading (Which : Side) return String is
        (Shown_Name (View, Which) & (if View.Doc.Modified (Which) then " *" else ""));
      Chosen_From, Chosen_To : Natural;
   begin
      --  The page the texts are on, as Quick Look's is.
      Rectangles.Append (Rectangle_Command'(0, 0, Layout.Width, Layout.Height, Pane_Color));
      Rectangles.Append (Rectangle_Command'(0, 0, Layout.Width, Layout.Bar_Height, Toolbar_Color));
      Rectangles.Append
        (Rectangle_Command'(0, (if Layout.Bar_Height > 0 then Layout.Bar_Height - 1 else 0), Layout.Width, 1,
                            Border_Color));
      for Which in Button loop
         declare
            Area   : constant Box := Layout.Buttons (Which);
            Active : constant Boolean := Enabled (View, Which);
            Parts  : constant Guikit.Layout.Toolbar_Button_Area :=
              Guikit.Layout.Toolbar_Button_Area_Of
                (Area.X, Area.Y, Area.Width, Area.Height, LH,
                 Group_Before => Begins_Group (Which),
                 Group_After  => Ends_Group (Which));
         begin
            if Area.Width > 0 then
               if Begins_Group (Which) then
                  Guikit.Widgets.Draw_Toolbar_Divider
                    (Rectangles, Layout.Width, Layout.Height, Area.X, 0, Layout.Bar_Height);
               end if;
               Guikit.Widgets.Draw_Toolbar_Button
                 (Rectangles, Layout.Width, Layout.Height, Parts,
                  Hovered => Hovered (Area),
                  Pressed => Pressed (Area),
                  --  Lit in the unusual case: whitespace counts.
                  On      => Which = Whitespace_Button and then Active and then not View.Doc.Ignore_Whitespace);
               Guikit.Glyph_Icons.Draw
                 (Drawn.Triangles, Layout.Width, Layout.Height, Glyph (Which), Parts.Icon_X, Parts.Icon_Y,
                  Parts.Icon_Size, (if Active then Text_Color else Disabled_Text_Color));
               if Pointer.Rested and then Hovered (Area) then
                  Guikit.Widgets.Draw_Hover_Tooltip
                    (Drawn.Overlay_Rectangles, Drawn.Overlay_Text, Layout.Width, Layout.Height,
                     Pointer_X   => Pointer.X,
                     Pointer_Y   => Pointer.Y,
                     Label       => Tooltip (View, Which),
                     Line_Height => LH);
               end if;
            end if;
         end;
      end loop;
      if Layout.Search.Width > 0 then
         Guikit.Text_Fields.Selected_Range (View.Search, Chosen_From, Chosen_To);
         Guikit.Widgets.Draw_Search_Field
           (Rectangles, Drawn.Text, Layout.Width, Layout.Height,
            Layout.Search.X, Layout.Search.Y, Layout.Search.Width, Layout.Search.Height,
            Text_X      => Layout.Search_X,
            Text_Width  => Layout.Search_W,
            Count_Width => Layout.Count_W,
            Content     => To_String (View.Search.Text),
            Cursor      => View.Search.Cursor,
            Placeholder => Localized ("filter.placeholder"),
            Count       =>
              Guikit.Display_Text.Count_Text
                (View.Current_Match, Natural (View.Matches.Length), Goes_On => View.Cut_Short),
            Line_Height => LH,
            Focused     => View.Searching,
            Hovered     => Hovered (Layout.Search),
            Pressed     => Pressed (Layout.Search),
            Selected_From => (if View.Searching then Chosen_From else 0),
            Selected_To   => (if View.Searching then Chosen_To else 0),
            Found         => View.Cut_Short or else not View.Matches.Is_Empty);
         for Which in Layout.Patterns'Range loop
            declare
               use type Files.Search_Bar.Control;
               Area : constant Box := Layout.Patterns (Which);
            begin
               Guikit.Widgets.Draw_Button
                 (Rectangles, Drawn.Text, Layout.Width, Layout.Height,
                  X           => Area.X,
                  Y           => Area.Y,
                  Room_Width  => Area.Width,
                  Room_Height => Area.Height,
                  Label       => +Files.Search_Bar.Pattern_Caption (Which),
                  Line_Height => LH,
                  Hovered     => Hovered (Area),
                  Pressed     => Pressed (Area),
                  On          => Which = Files.Search_Bar.Pattern_Switch and then View.Pattern);
               if Pointer.Rested and then Hovered (Area) then
                  Guikit.Widgets.Draw_Hover_Tooltip
                    (Drawn.Overlay_Rectangles, Drawn.Overlay_Text, Layout.Width, Layout.Height,
                     Pointer_X   => Pointer.X,
                     Pointer_Y   => Pointer.Y,
                     Label       => Localized (Files.Search_Bar.Pattern_Name_Key (Which)),
                     Line_Height => LH);
               end if;
            end;
         end loop;
      end if;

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
        (Rectangles, Drawn.Triangles, Drawn.Text, Layout.Width, Layout.Height, Layout.View, View.Doc.Rows,
         Left_Line'Access, Right_Line'Access,
         Scroll         => View.Scroll,
         Column_Scroll  => View.Column_Scroll,
         Current_Change => View.Current_Change,
         Line_Height    => LH,
         Matches        => View.Matches,
         Current_Match  => View.Current_Match,
         Selected       => View.Selected,
         Selected_On_Right => View.Selected_Side = Right_Side);

      if Layout.Status_Y > 0 then
         Rectangles.Append
           (Rectangle_Command'(0, Layout.Status_Y - Padding / 2, Layout.Width,
                               Layout.Height - (Layout.Status_Y - Padding / 2), Toolbar_Color));
         Write (Cell, Layout.Status_Y, (if Layout.Width > 2 * Cell then Layout.Width - 2 * Cell else 0),
                Status_Text (View), (if View.Message_Failed then Error_Text_Color else Text_Color));
      end if;
      Draw_Menu (View, Layout, Pointer, Drawn);
      if View.Helper.Open then
         Files.Regexp_Dialog.Draw
           (View.Helper, Layout.Helper, Layout.Width, Layout.Height, LH, Pointer.X, Pointer.Y,
            Drawn.Overlay_Rectangles, Drawn.Overlay_Text);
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

   --  Unless a row is already on screen, bring it to a few rows below the
   --  top; 0 is none.
   procedure Show_Row (View : in out State; Layout : Frame_Layout; Row : Natural) is
      Count : constant Natural := Natural (View.Doc.Rows.Length);
   begin
      if Row > 0 and then (Row <= View.Scroll or else Row > View.Scroll + Layout.View.Rows_Shown) then
         View.Scroll :=
           Natural'Min (DV.Max_Scroll (Count, Layout.View), (if Row > 3 then Row - 3 else 0));
      end if;
   end Show_Row;

   procedure Show_Current (View : in out State; Layout : Frame_Layout) is
   begin
      Show_Row (View, Layout, DV.First_Row_Of (View.Doc.Rows, View.Current_Change));
   end Show_Current;

   --  Search the texts again, as they or what is typed have changed: the
   --  match shown is the first from the row it was in on, or from the first
   --  row on screen, else the first of all.
   procedure Search_Again (View : in out State) is
      function Left_Line (Index : Positive) return String is (Line (View.Doc, Left_Side, Index));
      function Right_Line (Index : Positive) return String is (Line (View.Doc, Right_Side, Index));

      From : constant DV.Match :=
        (if View.Current_Match in 1 .. Natural (View.Matches.Length) then View.Matches (View.Current_Match)
         else (Row => View.Scroll + 1, others => <>));

      function Is_Before (Found : DV.Match) return Boolean is
        (Found.Row < From.Row
         or else (Found.Row = From.Row
                  and then (Found.On_Right < From.On_Right
                            or else (Found.On_Right = From.On_Right and then Found.First < From.First))));
   begin
      if View.Pattern then
         declare
            Search : Files.Regexp_Search.Search := Files.Regexp_Search.Started (To_String (View.Search.Text));

            procedure Next (Content : String; From : Positive; First : out Positive; Last : out Natural) is
            begin
               Files.Regexp_Search.Next (Search, Content, From, First, Last);
            end Next;
         begin
            View.Matches := DV.Find (View.Doc.Rows, Left_Line'Access, Right_Line'Access, Next'Access);
            View.Cut_Short := Search.Cut_Short;
         end;
      else
         View.Matches := DV.Find (View.Doc.Rows, Left_Line'Access, Right_Line'Access, To_String (View.Search.Text));
         View.Cut_Short := False;
      end if;
      View.Current_Match := (if View.Matches.Is_Empty then 0 else 1);
      for Index in 1 .. Natural (View.Matches.Length) loop
         if not Is_Before (View.Matches (Index)) then
            View.Current_Match := Index;
            exit;
         end if;
      end loop;
   end Search_Again;

   procedure Show_Match (View : in out State; Layout : Frame_Layout) is
   begin
      if View.Current_Match > 0 then
         Show_Row (View, Layout, View.Matches (View.Current_Match).Row);
         View.Column_Scroll :=
           DV.Column_Scroll_To_Show (View.Matches (View.Current_Match), Layout.View, View.Column_Scroll);
      end if;
   end Show_Match;

   function Has_Selection (View : State) return Boolean is
     (TP."<" (View.Selected.From, View.Selected.To));

   procedure Clear_Selection (View : in out State) is
   begin
      View.Held := TP.No_Selection;
      View.Selected := TP.No_Selection;
      View.Selecting := False;
   end Clear_Selection;

   --  A side's line without its line end.
   function Content_Of (View : State; Which : Side; Index : Positive) return String is
     (DV.Line_Content (Line (View.Doc, Which, Index)));

   function Lines_In (View : State; Which : Side) return Natural is (Natural (View.Doc.Lines (Which).Length));

   function Selected_Text (View : State; Line_Break : String) return String is
      function Line (Index : Positive) return String is (Content_Of (View, View.Selected_Side, Index));
   begin
      return
        (if Has_Selection (View)
         then TP.Selected_Text (Lines_In (View, View.Selected_Side), Line'Access, View.Selected, Line_Break)
         else "");
   end Selected_Text;

   procedure Select_All (View : in out State) is
      Count : constant Natural := Lines_In (View, View.Selected_Side);
   begin
      Clear_Selection (View);
      if Length (View.Problem) = 0 and then Count > 0 then
         View.Selected := ((1, 1), (Count, Content_Of (View, View.Selected_Side, Count)'Length + 1));
         View.Held := View.Selected;
      end if;
   end Select_All;

   procedure Open_Menu (View : in out State; X, Y : Natural; On_Side : Side) is
   begin
      View.Menu_Open := True;
      View.Menu_X := X;
      View.Menu_Y := Y;
      View.Menu_Side := On_Side;
      View.Menu_Row := 0;
      View.Dragging := False;
      View.Selecting := False;
   end Open_Menu;

   procedure Right_Click
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer)
   is
      Shown : DV.View_Layout renames Layout.View;
   begin
      View.Menu_Open := False;
      if View.Helper.Open or else Length (View.Problem) > 0 or else X < 0 or else Y < Shown.Y
        or else Y >= Shown.Y + Shown.Rows_Shown * Layout.Line_Height
      then
         return;
      elsif X in Shown.Left_X .. Shown.Middle_X - 1 then
         Open_Menu (View, X, Y, Left_Side);
      elsif X in Shown.Right_X .. Shown.Bar_X - 1 then
         Open_Menu (View, X, Y, Right_Side);
      end if;
   end Right_Click;

   --  Close the menu, doing what a row of it says when it can be done.
   procedure Choose (View : in out State; Command : Files.Commands.Command_Id) is
   begin
      View.Menu_Open := False;
      if Can_Run (View, Command) then
         case Command is
            when Files.Commands.Copy_Selected_Items_Command =>
               View.Copy_Wanted := True;
            when Files.Commands.Select_All_Command =>
               View.Selected_Side := View.Menu_Side;
               Select_All (View);
            when others =>
               null;
         end case;
      end if;
   end Choose;

   function Menu_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean
   is
      use Guikit.Input;
      Plain : constant Boolean := Modifiers = No_Modifiers;
      Menu  : constant Menus.Context_Menu_Layout := Menu_Of (View, Layout);
      Step  : Integer;
      Row   : Integer := View.Menu_Row;
   begin
      if not View.Menu_Open then
         if ((Key = Key_Menu and then Plain)
             or else (Key = Key_F10 and then Modifiers = Modifier_Set'[Shift_Key => True, others => False]))
           and then Length (View.Problem) = 0
         then
            Open_Menu
              (View,
               (if View.Selected_Side = Right_Side then Layout.View.Right_X else Layout.View.Left_X)
               + Layout.View.Gutter_Width,
               Layout.View.Y, View.Selected_Side);
            return True;
         end if;
         return False;
      elsif not Plain then
         return True;
      elsif Key = Key_Escape then
         View.Menu_Open := False;
      elsif Key = Key_Return then
         Choose
           (View,
            (if View.Menu_Row in 1 .. Menu.Row_Count then Menu.Rows (View.Menu_Row).Command
             else Files.Commands.No_Command));
      else
         --  On to the next row that can be chosen, one at a time.
         Step := List_Step (Grid_Navigation_Of (Key), Menu.Row_Count);
         if Step /= 0 then
            if abs Step >= Menu.Row_Count then
               Row := (if Step > 0 then Menu.Row_Count + 1 else 0);
               Step := (if Step > 0 then -1 else 1);
            elsif Row = 0 and then Step < 0 then
               Row := Menu.Row_Count + 1;
            end if;
            loop
               Row := Row + Step;
               exit when Row not in 1 .. Menu.Row_Count;
               if Can_Run (View, Menu.Rows (Row).Command) then
                  View.Menu_Row := Row;
                  exit;
               end if;
            end loop;
         end if;
      end if;
      return True;
   end Menu_Key;

   --  Where in the selected side's text the pointer is.
   function Spot_At (View : State; Layout : Frame_Layout; X, Y : Integer) return TP.Place is
      function Line (Index : Positive) return String is (Files.Diffing.Line (View.Doc, View.Selected_Side, Index));
   begin
      return DV.Place_At
        (Layout.View, View.Doc.Rows, Line'Access, View.Selected_Side = Right_Side, View.Scroll, View.Column_Scroll,
         X, Y, Layout.Line_Height);
   end Spot_At;

   --  What a place stands for, by what the press selected by.
   function Piece_At (View : State; Spot : TP.Place) return TP.Selection is
      Content : constant String := Content_Of (View, View.Selected_Side, Spot.Line);
      Piece   : TP.Selection :=
        (case View.Selected_By is
            when Files.Quick_Look.By_Character => (Spot, Spot),
            when Files.Quick_Look.By_Word      => TP.Word_At (Content, Spot.Byte),
            when Files.Quick_Look.By_Line      => ((1, 1), (1, Content'Length + 1)));
   begin
      Piece.From.Line := Spot.Line;
      Piece.To.Line := Spot.Line;
      return Piece;
   end Piece_At;

   --  What is selected goes from the press on to the pointer.
   procedure Extend_To (View : in out State; Layout : Frame_Layout; X, Y : Integer) is
      Piece : TP.Selection;
   begin
      if Lines_In (View, View.Selected_Side) > 0 then
         Piece := Piece_At (View, Spot_At (View, Layout, X, Y));
         View.Selected :=
           (From => (if TP."<" (Piece.From, View.Held.From) then Piece.From else View.Held.From),
            To   => (if TP."<" (View.Held.To, Piece.To) then Piece.To else View.Held.To));
      end if;
   end Extend_To;

   --  A press on a row of the texts.
   procedure Press_Text
     (View   : in out State;
      Layout : Frame_Layout;
      Row    : DV.Row;
      X, Y   : Integer;
      Clicks : Positive;
      Extend : Boolean)
   is
      On_Right : constant Boolean := X >= Layout.View.Right_X;
      Pressed  : constant Side := (if On_Right then Right_Side else Left_Side);
      Side_X   : constant Natural := (if On_Right then Layout.View.Right_X else Layout.View.Left_X);
   begin
      if not On_Right and then X >= Layout.View.Middle_X then
         return;
      elsif (if On_Right then Row.Right else Row.Left) = 0 then
         Clear_Selection (View);
         return;
      end if;
      if not Extend or else Pressed /= View.Selected_Side then
         View.Selected_Side := Pressed;
         View.Selected_By :=
           (if Clicks = 3 or else X < Side_X + Layout.View.Gutter_Width then Files.Quick_Look.By_Line
            elsif Clicks = 2 then Files.Quick_Look.By_Word
            else Files.Quick_Look.By_Character);
         View.Held := Piece_At (View, Spot_At (View, Layout, X, Y));
         View.Selected := View.Held;
      else
         Extend_To (View, Layout, X, Y);
      end if;
      View.Selecting := True;
   end Press_Text;

   --  The caret's place in what is typed for a press at X: as the field was
   --  drawn, scrolled to its caret while it had the keyboard.
   function Caret_At (View : State; Layout : Frame_Layout; X : Integer) return Natural is
      Content : constant String := To_String (View.Search.Text);
      Shown   : constant Guikit.Text_Fields.View :=
        (if View.Searching
         then Guikit.Text_Fields.View_Of
                (Content, View.Search.Cursor, Layout.Search_W, Layout.Line_Height,
                 Guikit.Layout.Caret_Width (Layout.Line_Height))
         else (others => <>));
   begin
      return Guikit.Text_Fields.Cursor_At
        (Content,
         Skip_Bytes  => Shown.Skip_Bytes,
         Click_X     => Integer'Max (0, X - Layout.Search_X),
         Field_Width => Layout.Search_W,
         Line_Height => Layout.Line_Height,
         Cut_Columns => Shown.Cut_Columns);
   end Caret_At;

   procedure Focus_Search (View : in out State) is
   begin
      if Length (View.Problem) = 0 then
         Quiet (View);
         if not View.Searching then
            View.Searching := True;
            Guikit.Text_Fields.Place_Caret (View.Search, Length (View.Search.Text));
         end if;
      end if;
   end Focus_Search;

   --  What is typed is now Field.
   procedure Set_Search (View : in out State; Layout : Frame_Layout; Field : Guikit.Text_Fields.Field_State) is
      Changed : constant Boolean := Field.Text /= View.Search.Text;
   begin
      View.Search := Field;
      if Changed then
         Search_Again (View);
         Show_Match (View, Layout);
      end if;
   end Set_Search;

   procedure Type_Text
     (View    : in out State;
      Layout  : Frame_Layout;
      Content : String)
   is
      Last  : Natural := Content'First - 1;
      Field : Guikit.Text_Fields.Field_State := View.Search;
   begin
      while Last < Content'Last and then Content (Last + 1) not in ASCII.NUL .. ASCII.US | ASCII.DEL loop
         Last := Last + 1;
      end loop;
      if View.Helper.Open then
         Files.Regexp_Dialog.Type_Text (View.Helper, Content (Content'First .. Last));
      elsif View.Searching and then Last >= Content'First then
         Guikit.Text_Fields.Insert (Field, Content (Content'First .. Last));
         Set_Search (View, Layout, Field);
      end if;
   end Type_Text;

   --  Take the search field's text for an expression, or for words.
   procedure Set_Pattern (View : in out State; Layout : Frame_Layout; On : Boolean) is
   begin
      View.Pattern := On;
      Search_Again (View);
      Show_Match (View, Layout);
   end Set_Pattern;

   --  Open the regexp helper, which tries its expression on both texts.
   procedure Open_Helper (View : in out State) is
      Tried_On : Guikit.Regexp_Builder.Samples := (Are_Lines => True, others => <>);
   begin
      for Which in Side loop
         for Index in 1 .. Lines_In (View, Which) loop
            exit when Natural (Tried_On.Texts.Length) >= Guikit.Regexp_Builder.Most_Samples;
            declare
               Text : constant String := DV.Shown_Text (Line (View.Doc, Which, Index));
            begin
               if Text /= "" then
                  Tried_On.Texts.Append (+Text);
               end if;
            end;
         end loop;
      end loop;
      Files.Regexp_Dialog.Start
        (View.Helper, To_String (View.Search.Text), Is_Expression => View.Pattern, Tried_On => Tried_On);
   end Open_Helper;

   --  Do what became of the helper: close it, or take its expression over.
   procedure Follow_Helper (View : in out State; Layout : Frame_Layout; Answer : Files.Regexp_Forms.Outcome) is
      Expression : constant Unbounded_String := View.Helper.Draft.Expression;
   begin
      if Length (View.Helper.Copied) > 0 then
         View.Copied := View.Helper.Copied;
         View.Helper.Copied := Null_Unbounded_String;
      end if;
      case Answer is
         when Files.Regexp_Forms.Goes_On   =>
            null;
         when Files.Regexp_Forms.Cancelled =>
            View.Helper := (others => <>);
         when Files.Regexp_Forms.Accepted  =>
            View.Helper := (others => <>);
            View.Search := (Text => Expression, Cursor => Length (Expression), others => <>);
            View.Searching := True;
            Set_Pattern (View, Layout, On => True);
      end case;
   end Follow_Helper;

   function Helper_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean is
   begin
      if View.Helper.Open then
         Follow_Helper (View, Layout, Files.Regexp_Dialog.Press_Key (View.Helper, Key, Modifiers));
         return True;
      end if;
      return False;
   end Helper_Key;

   function Field_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean
   is
      use Guikit.Input;
      Taken : constant String := Guikit.Text_Fields.Selected_Text (View.Search);
      Field : Guikit.Text_Fields.Field_State := View.Search;
   begin
      if not View.Searching or else not Control_Only (Modifiers) then
         return False;
      elsif Key = Key_A then
         Guikit.Text_Fields.Choose_All (View.Search);
         return True;
      elsif (Key = Key_C or else Key = Key_Insert or else Key = Key_X) and then Taken /= "" then
         View.Copied := To_Unbounded_String (Taken);
         if Key = Key_X then
            Guikit.Text_Fields.Insert (Field, "");
            Set_Search (View, Layout, Field);
         end if;
         return True;
      end if;
      return False;
   end Field_Key;

   function Search_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean
   is
      use Guikit.Input;
      Content : constant String := To_String (View.Search.Text);
      Count   : constant Natural := Natural (View.Matches.Length);
      Plain   : constant Boolean := Modifiers = No_Modifiers;
      Shift   : constant Boolean := Modifiers = Modifier_Set'[Shift_Key => True, others => False];
      By_Word : constant Boolean := Modifiers (Control_Key);
   begin
      if Key = Key_Escape and then Plain and then (View.Searching or else Content /= "") then
         View.Searching := False;
         View.Search := (others => <>);
         View.Matches.Clear;
         View.Current_Match := 0;
         View.Cut_Short := False;
         return True;
      elsif (Key = Key_F3 or else (Key = Key_Return and then View.Searching)) and then (Plain or else Shift) then
         if Count > 0 then
            View.Current_Match :=
              (if Shift then (if View.Current_Match > 1 then View.Current_Match - 1 else Count)
               else View.Current_Match mod Count + 1);
            Show_Match (View, Layout);
         end if;
         return True;
      elsif not View.Searching or else Modifiers (Alt_Key) or else Modifiers (Meta_Key) then
         return False;
      end if;
      case Key is
         when Key_Backspace | Key_Delete =>
            declare
               Field : Guikit.Text_Fields.Field_State := View.Search;
            begin
               Guikit.Text_Fields.Delete (Field, Backward => Key = Key_Backspace, By_Word => By_Word);
               Set_Search (View, Layout, Field);
            end;
            return True;
         when Key_Left | Key_Right =>
            Guikit.Text_Fields.Place_Caret
              (View.Search,
               Guikit.Bidi.Caret_Step (Content, View.Search.Cursor, Rightward => Key = Key_Right, By_Word => By_Word),
               Extend => Modifiers (Shift_Key));
            return True;
         when Key_Home =>
            Guikit.Text_Fields.Place_Caret (View.Search, 0, Extend => Modifiers (Shift_Key));
            return True;
         when Key_End =>
            Guikit.Text_Fields.Place_Caret (View.Search, Content'Length, Extend => Modifiers (Shift_Key));
            return True;
         when Key_N | Key_P | Key_W | Key_Space =>
            return not By_Word;
         when others =>
            return False;
      end case;
   end Search_Key;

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
      Clear_Selection (View);
      --  The change is gone: the one after it has taken its number.
      View.Current_Change := Change;
      Clamp (View, Layout);
      Search_Again (View);
   end Copy;

   procedure Undo (View : in out State; Layout : Frame_Layout) is
   begin
      Quiet (View);
      if Files.Diffing.Undo (View.Doc) then
         Clear_Selection (View);
         Clamp (View, Layout);
         Search_Again (View);
         Show_Current (View, Layout);
      end if;
   end Undo;

   procedure Toggle_Whitespace (View : in out State; Layout : Frame_Layout) is
   begin
      Quiet (View);
      Files.Diffing.Set_Ignore_Whitespace (View.Doc, not View.Doc.Ignore_Whitespace);
      Clamp (View, Layout);
      Search_Again (View);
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
      Limit    : constant Natural := DV.Max_Scroll (Natural (View.Doc.Rows.Length), Layout.View);
      --  A match may be shown further right than the keys go.
      Furthest : constant Natural := Natural'Max (2000, View.Column_Scroll);
   begin
      View.Scroll := Natural (Integer'Max (0, Integer'Min (Limit, View.Scroll + Rows)));
      View.Column_Scroll := Natural (Integer'Max (0, Integer'Min (Furthest, View.Column_Scroll + Columns)));
   end Scroll_By;

   procedure Turn_Wheel (View : in out State; Layout : Frame_Layout; Rows : Integer) is
   begin
      if View.Helper.Open then
         Guikit.Row_Form.Scroll (View.Helper.Form, Rows);
      else
         View.Menu_Open := False;
         Scroll_By (View, Layout, Rows);
      end if;
   end Turn_Wheel;

   procedure Click
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer;
      Clicks : Positive := 1;
      Extend : Boolean := False) is
      use type Files.Search_Bar.Control;
   begin
      if View.Helper.Open then
         Follow_Helper
           (View, Layout,
            Files.Regexp_Dialog.Click (View.Helper, Layout.Helper, Layout.Line_Height, X, Y, Clicks, Extend));
         return;
      end if;
      if View.Menu_Open then
         declare
            Menu : constant Menus.Context_Menu_Layout := Menu_Of (View, Layout);
            Row  : constant Natural :=
              (if X < 0 or else Y < 0 then 0 else Files.Rendering.Hit.Context_Menu_Row_At (Menu, X, Y));
         begin
            if Row > 0 then
               Choose (View, Menu.Rows (Row).Command);
            else
               View.Menu_Open := False;
            end if;
         end;
         return;
      end if;
      if Inside (Layout.Search, X, Y) then
         declare
            Caret  : constant Natural := Caret_At (View, Layout, X);
            Had_It : constant Boolean := View.Searching;
         begin
            Focus_Search (View);
            if Clicks = 1 then
               Guikit.Text_Fields.Place_Caret (View.Search, Caret, Extend => Extend and then Had_It);
               View.Search_Drag := View.Searching;
               View.Search_Press := X;
            elsif Clicks = 2 then
               Guikit.Text_Fields.Choose_Word (View.Search, Caret);
            else
               Guikit.Text_Fields.Choose_All (View.Search);
            end if;
         end;
         return;
      end if;
      for Which in Layout.Patterns'Range loop
         if Inside (Layout.Patterns (Which), X, Y) then
            if Which = Files.Search_Bar.Pattern_Helper then
               Open_Helper (View);
            else
               Focus_Search (View);
               Set_Pattern (View, Layout, On => not View.Pattern);
            end if;
            return;
         end if;
      end loop;
      --  A press anywhere else takes the keyboard from the field; what it
      --  found stays marked.
      View.Searching := False;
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
               Press_Text (View, Layout, View.Doc.Rows (Found.Row), X, Y, Clicks, Extend);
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
      X      : Integer;
      Y      : Integer)
   is
      Count  : constant Natural := Natural (View.Doc.Rows.Length);
      Wanted : constant Integer := Y - Layout.View.Y - View.Drag_Grip;
   begin
      if View.Helper.Open then
         Files.Regexp_Dialog.Drag_To (View.Helper, X, Y);
         return;
      end if;
      --  In a long text one pixel is several rows: a thumb already there
      --  keeps the row it is at.
      if View.Dragging
        and then DV.Thumb_Of (Count, Layout.View, View.Scroll, Layout.Line_Height).Offset /= Wanted
      then
         View.Scroll := DV.Scroll_At (Count, Layout.View, Wanted, Layout.Line_Height);
      elsif View.Selecting then
         Extend_To (View, Layout, X, Y);
      elsif View.Search_Drag and then X /= View.Search_Press then
         View.Search_Press := Integer'First;
         Guikit.Text_Fields.Place_Caret (View.Search, Caret_At (View, Layout, X), Extend => True);
      end if;
   end Drag_To;

   function Auto_Scroll
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer)
      return Boolean
   is
      use type Files.Quick_Look.Selection_Unit;
      Most_Rows    : constant := 4;
      Cells        : constant := 2;
      Before       : constant Natural := View.Scroll;
      Before_Cells : constant Natural := View.Column_Scroll;
      Side_X       : constant Natural :=
        (if View.Selected_Side = Right_Side then Layout.View.Right_X else Layout.View.Left_X);
      Across       : Integer := 0;
   begin
      if not View.Selecting or else Lines_In (View, View.Selected_Side) = 0 then
         return False;
      end if;
      --  By line there is nothing to reach at the sides.
      if View.Selected_By /= Files.Quick_Look.By_Line then
         if X < Side_X + Layout.View.Gutter_Width then
            Across := -Cells;
         elsif X >= Side_X + Layout.View.Side_Width
           and then View.Column_Scroll + Layout.View.Columns
             < Guikit.Utf8.Display_Units
                 (DV.Shown_Text (Line (View.Doc, View.Selected_Side, Spot_At (View, Layout, X, Y).Line)))
         then
            Across := Cells;
         end if;
      end if;
      Scroll_By
        (View, Layout,
         Rows    =>
           Files.Rendering.Layouts.Marquee_Auto_Scroll_Step
             (Cursor_Y      => Integer'Max (0, Y),
              Region_Top    => Layout.View.Y - Layout.Line_Height,
              Region_Bottom => Layout.View.Y + (Layout.View.Rows_Shown + 1) * Layout.Line_Height,
              Line_Height   => Layout.Line_Height,
              Max_Step      => Most_Rows),
         Columns => Across);
      if View.Scroll = Before and then View.Column_Scroll = Before_Cells then
         return False;
      end if;
      Extend_To (View, Layout, X, Y);
      return True;
   end Auto_Scroll;

   procedure End_Drag (View : in out State) is
   begin
      View.Dragging := False;
      View.Selecting := False;
      View.Search_Drag := False;
      View.Helper.Selecting := False;
      View.Helper.Scrolling := False;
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

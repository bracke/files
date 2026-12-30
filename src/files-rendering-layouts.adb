with Files.UI_Types;
with Ada.Containers;
with Ada.Strings;
with Ada.Strings.Unbounded;

with Files.Localization;
with Guikit.Utf8;
with Files.Rendering.Geometry;
with Files.Rendering.Labels;

package body Files.Rendering.Layouts is

   --  Its height for a snapshot, and so the toolbar's top (Toolbar_Y): 0
   --  with one tab, and in the settings' own window and a preview's.
   function Tabs_Height (Snapshot : View_Snapshot; Line_Height : Positive) return Natural;

   use Files.Rendering.Geometry;
   use Files.Rendering.Labels;
   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Files.UI_Types.Focus_Target;
   use type Files.Preference_Types.View_Mode;

   function Free_Space_Label_Width
     (Snapshot : View_Snapshot; Line_Height : Positive) return Natural
   is
      Label  : constant String := Free_Space_Label (Snapshot);
      Cell_W : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
   begin
      --  Bar mode reserves a fixed-width band for the graphical bar.
      if Free_Space_Bar_Active (Snapshot) then
         return Guikit.Layout.Saturating_Multiply (Line_Height, 3);
      end if;

      return Guikit.Layout.Saturating_Multiply (Guikit.Utf8.Display_Units (Label), Cell_W);
   end Free_Space_Label_Width;

   function Metrics_For
     (Mode        : Files.Preference_Types.View_Mode;
      Main_Width  : Natural;
      Line_Height : Positive;
      Icon_Zoom   : Positive)
      return Guikit.Item_Grid.Cell_Metrics
   is
   begin
      return
        Guikit.Item_Grid.Cell_Metrics_For
          (Grid_View (Mode), Main_Width, Item_Line_Height (Line_Height, Mode, Icon_Zoom),
           Item_Icon_Zoom (Mode, Icon_Zoom));
   end Metrics_For;

   function Calculate_Layout
     (Snapshot : View_Snapshot; Width : Natural; Height : Natural; Line_Height : Positive) return Layout_Metrics
   is separate;

   function Calculate_Frame_Layout
     (Snapshot : View_Snapshot; Width : Natural; Height : Natural; Line_Height : Positive) return Frame_Layout
   is separate;

   function Place_Item_Layout
     (Snapshot   : View_Snapshot; Layout : Layout_Metrics; Line_Height : Positive; Whole_Content : Boolean := False;
      Window_Top : Natural := 0; Window_Height : Natural := 0; Extra_Height : Natural := 0)
      return Placed_Item_Layout
   is separate;

   function Calculate_Item_Layout
     (Snapshot : View_Snapshot; Layout : Layout_Metrics; Line_Height : Positive) return Item_Layout_Vectors.Vector
   is separate;

   function Calculate_Main_View_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Main_View_Layout
 is separate;

   function Row_Position_Of
     (Snapshot      : View_Snapshot;
      Visible_Index : Natural)
      return Natural
 is separate;

   function Main_View_Wheel_Lines
     (Main : Main_View_Layout; Line_Height : Positive; Maximum : Natural; Lines : Integer) return Natural
   is separate;

   function Lines_For_Offset
     (Main        : Main_View_Layout;
      Line_Height : Positive;
      Target      : Natural;
      Up          : Boolean)
      return Natural
   is
      LH      : constant Long_Long_Integer := Long_Long_Integer (Line_Height);
      Px      : constant Long_Long_Integer := Long_Long_Integer (Target);
      Last_Px : constant Long_Long_Integer := Long_Long_Integer (Main.Max_Scroll_Pixels);
      Fewest  : constant Long_Long_Integer := (Px + LH - 1) / LH;
   begin
      if Main.Row_Stride < Line_Height then
         return Natural (if Up then Px / LH else Fewest);
      end if;
      return Natural
        (if Up and then Px < Last_Px and then Fewest * LH >= Last_Px then Fewest - 1 else Fewest);
   end Lines_For_Offset;

   function Scroll_Lines_Revealing
     (Snapshot      : View_Snapshot;
      Layout        : Layout_Metrics;
      Line_Height   : Positive;
      Visible_Index : Positive)
      return Natural
 is separate;

   function Main_View_Page_Rows
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Positive
 is separate;

   procedure Marquee_Rect
     (Start_X   : Natural;
      Start_Y   : Natural;
      Current_X : Natural;
      Current_Y : Natural;
      X         : out Natural;
      Y         : out Natural;
      Width     : out Natural;
      Height    : out Natural)
      renames Guikit.Item_Grid.Marquee_Rect;

   function Marquee_Band_Of
     (Origin_X, Origin_Y, Cursor_X, Cursor_Y : Integer;
      Scroll_Pixels                          : Natural)
      return Marquee_Band
   is
      Scroll : constant Integer := Integer (Scroll_Pixels);
      Band   : Marquee_Band;
   begin
      Marquee_Rect
        (Start_X   => Natural'Max (0, Origin_X),
         Start_Y   => Natural'Max (0, Origin_Y),
         Current_X => Natural'Max (0, Cursor_X),
         Current_Y => Natural'Max (0, Cursor_Y),
         X         => Band.Screen_X,
         Y         => Band.Screen_Y,
         Width     => Band.Screen_Width,
         Height    => Band.Screen_Height);
      Marquee_Rect
        (Start_X   => Natural'Max (0, Origin_X),
         Start_Y   => Natural'Max (0, Origin_Y + Scroll),
         Current_X => Natural'Max (0, Cursor_X),
         Current_Y => Natural'Max (0, Cursor_Y + Scroll),
         X         => Band.Content_X,
         Y         => Band.Content_Y,
         Width     => Band.Content_Width,
         Height    => Band.Content_Height);
      return Band;
   end Marquee_Band_Of;

   function Marquee_Auto_Scroll_Step
     (Cursor_Y      : Integer;
      Region_Top    : Integer;
      Region_Bottom : Integer;
      Line_Height   : Positive;
      Max_Step      : Positive := 4)
      return Integer
   is separate;

   procedure Rename_Field_Extent
     (Item        : Item_Layout;
      View_Mode   : Files.Preference_Types.View_Mode;
      Renaming    : Boolean;
      Field_X     : out Natural;
      Field_W     : out Natural;
      Line_Height : Positive) is
   begin
      Guikit.Item_Grid.Rename_Field_Extent (Item, Grid_View (View_Mode), Renaming, Field_X, Field_W, Line_Height);
   end Rename_Field_Extent;

   function Calculate_Command_Palette_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Command_Palette_Layout
 is separate;

   function Calculate_Root_Selector_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Root_Selector_Layout
   is separate;

   function Path_Favorite_Star_Region
     (Width       : Natural;
      Toolbar_Top : Natural;
      Line_Height : Positive)
      return Path_Favorite_Star_Bounds
 is separate;

   function Path_Field_Text_Region
     (Toolbar : Guikit.Layout.Toolbar_Layout; Width : Natural; Line_Height : Positive) return Field_Text_Region
     is separate;

   function Filter_Field_Text_Region
     (Toolbar : Guikit.Layout.Toolbar_Layout; Line_Height : Positive) return Field_Text_Region is separate;

   --  Of the three character cells it once took, less three tenths of what
   --  the chevron (some three tenths of the line height) leaves blank.
   function Breadcrumb_Separator_Width (Line_Height : Positive) return Positive is
     (Guikit.Layout.Saturating_Add
        (Guikit.Layout.Saturating_Multiply (Guikit.Layout.Caret_Advance_Width (Line_Height), 21) / 10,
         Guikit.Layout.Saturating_Multiply (Line_Height, 9) / 100));

   function Calculate_Breadcrumb_Layout
     (Snapshot    : View_Snapshot;
      Width       : Natural;
      Line_Height : Positive)
      return Breadcrumb_Segment_Layout_Vectors.Vector
 is separate;

   --  Height left for folder rows below the header and above any footer.
   function Tree_Content_Height
     (Snapshot : View_Snapshot;
      Layout   : Tree_Panel_Layout)
      return Natural
   is
      Reserved : constant Natural :=
        Guikit.Layout.Saturating_Add (Layout.Row_Height, Tree_Footer_Height (Snapshot, Layout));
   begin
      return (if Layout.Height > Reserved then Layout.Height - Reserved else 0);
   end Tree_Content_Height;

   function Calculate_Tree_Panel_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Tree_Panel_Layout
 is separate;

   function Tree_Row_Capacity (Snapshot : View_Snapshot; Layout : Tree_Panel_Layout) return Natural is separate;

   function Main_View_Max_Scroll (Main : Main_View_Layout; Line_Height : Positive) return Natural is separate;

   function Info_Pane_Max_Scroll (Info : Info_Pane_Layout; Line_Height : Positive) return Natural is separate;

   function Tree_Max_Scroll (Snapshot : View_Snapshot; Layout : Tree_Panel_Layout) return Natural is separate;

   function Calculate_Info_Pane_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Info_Pane_Layout
 is separate;

   function Calculate_Bottom_Bar_Layout
     (Width       : Natural;
      Sort_Field  : Files.Types.Sort_Field;
      Line_Height : Positive)
      return Guikit.Layout.Bottom_Bar_Layout
   is separate;

   function Toolbar_Height (Line_Height : Positive) return Natural is
     (Guikit.Layout.Saturating_Multiply (Line_Height, 2));

   function Tab_Bar_Height (Line_Height : Positive) return Natural is
     (Guikit.Layout.Saturating_Add (Line_Height, Line_Height / 2));

   function Tabs_Height (Snapshot : View_Snapshot; Line_Height : Positive) return Natural is
     (if Snapshot.Settings_Window or else Snapshot.Preview_Window or else Snapshot.Tab_Names.Is_Empty then 0
      else Tab_Bar_Height (Line_Height));

   function Toolbar_Y (Snapshot : View_Snapshot; Line_Height : Positive) return Natural is
     (Tabs_Height (Snapshot, Line_Height));

   function Main_Toolbar (Width : Natural; Line_Height : Positive) return Guikit.Layout.Toolbar_Layout is
      Result : Guikit.Layout.Toolbar_Layout := Guikit.Layout.Calculate_Toolbar_Layout (Width, Line_Height);
      Margin : constant Natural := Toolbar_Field_Margin (Line_Height);
      --  The field an eighth of the window, as it was beside the scope chip,
      --  and wide enough for a word.
      Field  : constant Natural :=
        Natural'Max
          ((if Width / 8 > Margin then Width / 8 - Margin else 0),
           Guikit.Layout.Saturating_Multiply (Line_Height, 5));
      Right  : constant Natural :=
        Natural'Min (Guikit.Layout.Saturating_Add (Field, Result.Button_Width), Width - Result.Left_Width);
   begin
      Result.Right_Width := Right;
      Result.Right_X := Width - Right;
      Result.Middle_Width := Result.Right_X - Result.Middle_X;
      return Result;
   end Main_Toolbar;

   function Search_Bar_Button_X (Toolbar : Guikit.Layout.Toolbar_Layout) return Natural is
     (Toolbar.Right_X
      + (if Toolbar.Right_Width > Toolbar.Button_Width then Toolbar.Right_Width - Toolbar.Button_Width else 0));

   function Bottom_Bar_Y (Height : Natural; Line_Height : Positive) return Natural is
     (if Height > Bottom_Bar_Height (Line_Height) then Height - Bottom_Bar_Height (Line_Height) else 0);

   function Bottom_Bar_Height (Line_Height : Positive) return Natural is
     (Guikit.Layout.Saturating_Add
        (Line_Height,
         Guikit.Layout.Saturating_Multiply
           (Guikit.Layout.Scaled (Guikit.Layout.Bottom_Bar_Padding, Line_Height), 2)));

   function View_Mode_Segments return Guikit.Segmented.Segment_Vectors.Vector
   is separate;

   procedure Zoom_Slider_Track
     (Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Track_X     : out Natural;
      Track_Width : out Natural)
   is separate;

   function Zoom_At_X
     (X           : Integer;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Limits      : Zoom_Limits)
      return Positive
   is separate;

   function Zoom_Knob_X
     (Zoom        : Positive;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Limits      : Zoom_Limits)
      return Natural
   is separate;

   procedure Split_Status_Region
     (Info_X           : Natural;
      Info_Width       : Natural;
      Free_Label_Width : Natural;
      Toggle_Width     : out Natural;
      Divider_X        : out Natural;
      Free_Field_X     : out Natural;
      Free_Field_Width : out Natural;
      Free_Region_Width : out Natural;
      Line_Height      : Positive)
   is separate;

   function Compute_Detail_Columns
     (Visible     : Files.Preference_Types.Detail_Column_Visibility;
      Widths      : Files.Preference_Types.Detail_Column_Widths;
      Order       : Files.Preference_Types.Detail_Column_Order;
      Content_X   : Natural;
      Content_W   : Natural;
      Line_Height : Positive;
      Pad         : Natural)
      return Detail_Column_Geometry_Array
 is separate;

   procedure Place_Result_Columns
     (Snapshot    : View_Snapshot;
      Line_Height : Positive;
      Columns     : in out Detail_Column_Geometry_Array;
      Folder      : out Detail_Column_Geometry;
      Found       : out Detail_Column_Geometry)
   is
      use type Files.UI_Types.Search_Scope;
      Name     : Detail_Column_Geometry renames Columns (Files.Preference_Types.Name_Column);
      --  The narrowest the name and these columns are worth showing at.
      Least    : constant Natural := Guikit.Layout.Saturating_Multiply (Line_Height, 6);
      Room     : constant Natural := Name.Width;
      In_Files : constant Boolean := Snapshot.Search_Scope = Files.UI_Types.Search_Contents;

      --  Take Share of the name's room, off its end, for Column.
      procedure Take (Column : out Detail_Column_Geometry; Share : Natural) is
         Width : constant Natural := Natural'Max (Least, Share);
      begin
         Column := (others => <>);
         if Name.Width >= Guikit.Layout.Saturating_Add (Width, Least) then
            Name.Width := Name.Width - Width;
            Column := (Visible => True, X => Name.X + Name.Width, Width => Width);
         end if;
      end Take;
   begin
      Folder := (others => <>);
      Found := (others => <>);
      if Snapshot.Search_Results_Active then
         if In_Files then
            Take (Found, Room / 5 * 2);
         end if;
         Take (Folder, (if In_Files then Room / 4 else Room / 5 * 2));
      end if;
   end Place_Result_Columns;

   function Main_Content_Rect (Layout : Layout_Metrics) return Content_Rectangle
 is separate;

   --  The grid's own header, which Place_Layout leaves above the rows.
   function Details_Header_Height
     (Content_H   : Natural;
      Line_Height : Positive)
      return Natural
     renames Guikit.Item_Grid.Details_Header_Height;

   function Path_Star_Reserve
     (Width       : Natural;
      Line_Height : Positive)
      return Natural
 is separate;

end Files.Rendering.Layouts;

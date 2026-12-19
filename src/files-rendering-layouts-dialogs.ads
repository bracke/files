with Ada.Strings.Unbounded;
with Files.UI_Types;
with Ada.Containers.Vectors;

--  The modal dialogs and popups that are not regions of the frame
--  (Frame_Layout): Quick Look, the label picker, the root selector's rows,
--  the paste-conflict dialog and the paste-progress overlay -- what each
--  one's drawing and its hit test both resolve against.
package Files.Rendering.Layouts.Dialogs is

   --  Geometry of the centered Quick Look overlay panel, its title and its
   --  inner content region (inside the padding, below the title band).
   type Quick_Look_Layout is record
      X          : Natural := 0;
      Y          : Natural := 0;
      Width      : Natural := 0;
      Height     : Natural := 0;
      Title_X    : Natural := 0;
      Title_Y    : Natural := 0;
      Title_W    : Natural := 0;
      Content_X  : Natural := 0;
      Content_Y  : Natural := 0;
      Content_Width  : Natural := 0;
      Content_Height : Natural := 0;
      --  Its close (X) button (Panel_Close_Button), drawn and hit alike.
      Close_Button : Close_Button_Layout;
   end record;

   --  Calculate the centered Quick Look overlay panel rectangle and its inner
   --  content region.
   --
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Quick Look panel and content-region geometry.
   function Calculate_Quick_Look_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Quick_Look_Layout;

   --  How many rows of text the Quick Look panel shows.
   --
   --  @param Panel The panel's geometry.
   --  @param Line_Height Text line height in pixels.
   --  @return Whole rows that fit its content region.
   function Quick_Look_Text_Rows
     (Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural is (Panel.Content_Height / Line_Height);

   --  The width a text preview's rows are drawn in: the content region less
   --  the room kept at its side for the scroll thumb.
   --
   --  @param Panel The panel's geometry.
   --  @param Line_Height Text line height in pixels.
   --  @return Width in pixels.
   function Quick_Look_Text_Width
     (Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural;

   --  One drawn row of a text preview: its text, the line of the preview it
   --  is part of, and where in that line (a byte index) it starts.
   type Quick_Look_Row is record
      Text  : Ada.Strings.Unbounded.Unbounded_String;
      Line  : Positive := 1;
      First : Positive := 1;
   end record;

   package Quick_Look_Row_Vectors is new Ada.Containers.Vectors (Positive, Quick_Look_Row);

   --  A text preview's lines as the rows the panel draws: a line wider than
   --  the panel continues on the next row, broken after a space where the
   --  row has one and between characters where it has none. The rows of a
   --  line, joined, are the line.
   --
   --  @param Look The preview shown.
   --  @param Panel The panel's geometry.
   --  @param Line_Height Text line height in pixels.
   --  @return The rows, top to bottom.
   function Quick_Look_Wrapped_Rows
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Quick_Look_Row_Vectors.Vector;

   --  How far a text preview scrolls, in wrapped rows: until its last row is
   --  the panel's last. The note that the file goes on past the preview is a row.
   --
   --  @param Look The preview shown.
   --  @param Panel The panel's geometry.
   --  @param Line_Height Text line height in pixels.
   --  @return The greatest scroll offset in lines; 0 when all of it fits.
   function Quick_Look_Max_Scroll
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural;

   type Label_Swatch_Bounds is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   type Label_Swatch_Array is
     array (1 .. Files.UI_Types.Swatch_Count) of Label_Swatch_Bounds;

   --  Geometry of the centered color-label picker overlay: the outer panel,
   --  its title and its row of clickable swatches. Swatches 1 .. 7
   --  correspond to the colors Red .. Gray (Files.Preference_Types.Real_Color_Label in
   --  order); the last, Files.UI_Types.Clear_Swatch, is the "None" clear swatch.
   type Label_Picker_Layout is record
      X           : Natural := 0;
      Y           : Natural := 0;
      Width       : Natural := 0;
      Height      : Natural := 0;
      Title_X     : Natural := 0;
      Title_Y     : Natural := 0;
      Title_W     : Natural := 0;
      Swatch_Size : Natural := 0;
      Swatches    : Label_Swatch_Array;
      Visible     : Boolean := False;
      --  Its close (X) button (Panel_Close_Button), drawn and hit alike.
      Close_Button : Close_Button_Layout;
   end record;

   --  Calculate the centered color-label picker overlay panel rectangle and its
   --  row of swatch rectangles.
   --
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Label-picker panel and swatch geometry.
   function Calculate_Label_Picker_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Label_Picker_Layout;

   type Root_Path_Layout is record
      Root_Index : Natural := 0;
      X          : Natural := 0;
      Y          : Natural := 0;
      Width      : Natural := 0;
      Height     : Natural := 0;
      Selected   : Boolean := False;
   end record;

   package Root_Path_Layout_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Root_Path_Layout);

   --  Calculate root-selector row rectangles.
   --
   --  @param Snapshot View snapshot containing root paths.
   --  @param Layout Root-selector dropdown layout.
   --  @return Root selector row rectangles in root path order.
   function Calculate_Root_Path_Layout
     (Snapshot : View_Snapshot;
      Layout   : Root_Selector_Layout)
      return Root_Path_Layout_Vectors.Vector;

   --  Geometry of the centered paste-conflict dialog: the outer panel, its four
   --  action buttons (left to right) and the "apply to all" toggle row.
   type Conflict_Dialog_Layout is record
      X            : Natural := 0;
      Y            : Natural := 0;
      Width        : Natural := 0;
      Height       : Natural := 0;
      Message_X      : Natural := 0;
      Message_Y      : Natural := 0;
      Message_Width  : Natural := 0;
      Message_Height : Natural := 0;
      Apply_X      : Natural := 0;
      Apply_Y      : Natural := 0;
      Apply_Width  : Natural := 0;
      Apply_Height : Natural := 0;
      Button_Y      : Natural := 0;
      Button_Height : Natural := 0;
      Replace_X    : Natural := 0;
      Skip_X       : Natural := 0;
      Rename_X     : Natural := 0;
      Cancel_X     : Natural := 0;
      Button_Width : Natural := 0;
      --  Its close (X) button (Panel_Close_Button), drawn and hit alike.
      Close_Button : Close_Button_Layout;
   end record;

   --  Compute the centered paste-conflict dialog geometry for a window.
   --
   --  @param Layout Overall layout metrics for the window.
   --  @param Line_Height Text line height in pixels.
   --  @return Panel, button, and toggle rectangles for the dialog.
   function Calculate_Conflict_Dialog_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Conflict_Dialog_Layout;

   --  Geometry of the centered paste-progress overlay: the outer panel, the
   --  progress-bar track, and the single Cancel button.
   type Paste_Progress_Layout is record
      X             : Natural := 0;
      Y             : Natural := 0;
      Width         : Natural := 0;
      Height        : Natural := 0;
      Message_X      : Natural := 0;
      Message_Y      : Natural := 0;
      Message_Width  : Natural := 0;
      Message_Height : Natural := 0;
      Bar_X         : Natural := 0;
      Bar_Y         : Natural := 0;
      Bar_Width     : Natural := 0;
      Bar_Height    : Natural := 0;
      Cancel_X      : Natural := 0;
      Cancel_Y      : Natural := 0;
      Cancel_Width  : Natural := 0;
      Cancel_Height : Natural := 0;
   end record;

   --  Compute the centered paste-progress overlay geometry for a window.
   --
   --  @param Layout Overall layout metrics for the window.
   --  @param Line_Height Text line height in pixels.
   --  @return Panel, progress-bar, and Cancel-button rectangles for the overlay.
   function Calculate_Paste_Progress_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Paste_Progress_Layout;

end Files.Rendering.Layouts.Dialogs;

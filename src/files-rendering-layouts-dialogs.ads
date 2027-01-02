with Files.Print_Types;
with Files.Search_Bar;
with Files.UI_Types;
with Ada.Containers.Vectors;

--  The modal dialogs and popups that are not regions of the frame
--  (Frame_Layout): Quick Look, the label picker, the root selector's rows,
--  the paste-conflict dialog and the paste-progress overlay -- what each
--  one's drawing and its hit test both resolve against.
package Files.Rendering.Layouts.Dialogs is

   --  The buttons of a preview's toolbar, left to right: open the item as a
   --  double click on it does, print it, the window over the whole screen, an image
   --  at its own size, and a document's page before and after.
   type Preview_Button is
     (Open_Button, Print_Button, Full_Screen_Button, Full_Size_Button, Previous_Page_Button, Next_Page_Button);

   --  The command each button runs, for the drawing and the hit test alike.
   Preview_Button_Commands : constant array (Preview_Button) of Files.Commands.Registered_Command_Id :=
     [Open_Button          => Files.Commands.Open_Selected_Items_Command,
      Print_Button         => Files.Commands.Print_Preview_Command,
      Full_Screen_Button   => Files.Commands.Toggle_Full_Screen_Command,
      Full_Size_Button     => Files.Commands.Toggle_Preview_Full_Size_Command,
      Previous_Page_Button => Files.Commands.Previous_Preview_Page_Command,
      Next_Page_Button     => Files.Commands.Next_Preview_Page_Command];

   type Preview_Button_Box is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   type Preview_Button_Boxes is array (Preview_Button) of Preview_Button_Box;

   --  The sound bar along the bottom of a music file's preview: the play
   --  button, a film's subtitles' where it has any or a song's three (whether
   --  the next one follows, repeating, shuffling), how far the sound has got,
   --  its position's slider, how long it is, and the volume's slider after its glyph. A part the bar has no
   --  room for has no width; without a height there is no bar.
   type Sound_Bar_Layout is record
      Box         : Preview_Button_Box;
      Play        : Preview_Button_Box;
      Switch      : Preview_Button_Box;
      Repeat      : Preview_Button_Box;
      Shuffle     : Preview_Button_Box;
      Elapsed     : Preview_Button_Box;
      Position    : Preview_Button_Box;
      Total       : Preview_Button_Box;
      Volume_Icon : Preview_Button_Box;
      Volume      : Preview_Button_Box;
   end record;

   --  The value a slider of a sound bar has at a point along it.
   --
   --  @param X The point; one beside the slider's track is its nearer end.
   --  @param Slider The slider.
   --  @param Line_Height Text line height in pixels.
   --  @param Most The value at the track's right end, 0 at its left.
   --  @return The value.
   function Slider_Value_At
     (X           : Integer;
      Slider      : Preview_Button_Box;
      Line_Height : Positive;
      Most        : Natural)
      return Natural;

   --  Where a slider's track begins and how long it is, and where on it a
   --  value sits: Slider_Value_At's inverse.
   --
   --  @param Slider The slider.
   --  @param Line_Height Text line height in pixels.
   --  @param Value The value.
   --  @param Most The value at the track's right end.
   --  @param Track_X The track's left end.
   --  @param Track_Width Its length; 0 when the slider has no room for one.
   --  @param Knob_X The value's place.
   procedure Slider_Track
     (Slider      : Preview_Button_Box;
      Line_Height : Positive;
      Value, Most : Natural;
      Track_X     : out Natural;
      Track_Width : out Natural;
      Knob_X      : out Natural);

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
      --  Its toolbar, looking and laid out as the window's: under the title,
      --  at the window's top in a preview's own window. No height when the
      --  panel has no room for it.
      Toolbar_Y      : Natural := 0;
      Toolbar_Height : Natural := 0;
      --  The toolbar's buttons; one the panel has no room for has no area,
      --  and is then neither drawn nor hit.
      Buttons        : Preview_Button_Boxes;
      --  Between the page buttons, the page shown and how many there are.
      Page_Label     : Preview_Button_Box;
      --  Under the title and the toolbar, down to the panel's bottom: where
      --  the scroll bars run, the content a little inside it.
      Body_Y         : Natural := 0;
      --  Along its bottom, under the content, when it is a music file's.
      Sound_Bar      : Sound_Bar_Layout;
   end record;

   --  Calculate the centered Quick Look overlay panel rectangle and its inner
   --  content region.
   --
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @param Whole Whether it is a preview's own window (View_Snapshot's
   --    Preview_Window), all panel but for the bottom bar.
   --  @param Sound Whether it has a sound bar (Sound_Bar_Snapshot's Shown).
   --  @param Switch The switch beside its play button (its Switch), a song's with two more;
   --    nothing but the bar's own parts depends on it.
   --  @return Quick Look panel and content-region geometry.
   function Calculate_Quick_Look_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive;
      Whole       : Boolean;
      Sound       : Boolean;
      Switch      : Files.Sound_Types.Sound_Switch := Files.Sound_Types.No_Switch)
      return Quick_Look_Layout;

   --  Whether a preview's toolbar has a button: Full size is an image's or
   --  a document's page's, the page buttons a document's.
   --
   --  @param Look The preview shown.
   --  @param Button The button.
   --  @return True when the button is drawn and hit.
   function Has_Preview_Button (Look : Quick_Look_Snapshot; Button : Preview_Button) return Boolean;

   --  The buttons beside a preview's search field, as the search bar has them:
   --  the one that takes its text for a regular expression, and the one that
   --  opens the regexp helper.
   type Pattern_Button_Boxes is array (Files.Search_Bar.Pattern_Control) of Preview_Button_Box;

   --  Where they are at the toolbar's right end; the compare window has its
   --  own there too.
   --
   --  @param Window_Width The window's width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The buttons, Y counted from the toolbar's top; without a width
   --    when the toolbar has no room for the search.
   function Preview_Pattern_Buttons (Window_Width : Natural; Line_Height : Positive) return Pattern_Button_Boxes;

   --  The search field in the toolbar of a preview's own window: as wide as a
   --  window's filter field, moved left by the buttons beside it; its text
   --  leaves room at the end for the count of matches.
   --
   --  @param Window_Width The window's width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The field; no width when the toolbar has no room for it.
   function Preview_Search_Region (Window_Width : Natural; Line_Height : Positive) return Field_Text_Region;

   --  The width of the count of matches at the search field's end, and of
   --  the page shown between the page buttons.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return Width in pixels.
   function Match_Count_Width (Line_Height : Positive) return Natural;

   --  The text row the match shown begins on.
   --
   --  @param Look The preview shown.
   --  @param Panel Its layout.
   --  @param Line_Height Text line height in pixels.
   --  @return The row; 0 when no match is shown.
   function Current_Match_Row
     (Look : Quick_Look_Snapshot; Panel : Quick_Look_Layout; Line_Height : Positive) return Natural;

   --  How many rows of text the Quick Look panel shows, at the text's zoom.
   --
   --  @param Look The preview shown.
   --  @param Panel The panel's geometry.
   --  @param Line_Height Text line height in pixels.
   --  @return Whole rows that fit its content region.
   function Quick_Look_Text_Rows
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural is (Panel.Content_Height / Preview_Line_Height (Look, Line_Height));

   --  The part of the panel's content region a text preview's text is in,
   --  beside its lines' numbers.
   type Preview_Text_Box is record
      X       : Natural := 0;
      Width   : Natural := 0;
      --  The room the numbers have left of X; 0 where there are none.
      Numbers : Natural := 0;
   end record;

   --  Where a text preview's text is, as it is drawn, wrapped and hit alike.
   --
   --  @param Look The preview.
   --  @param Panel Its panel (Calculate_Quick_Look_Layout).
   --  @param Line_Height Text line height in pixels, not zoomed.
   --  @return Its text's place.
   function Preview_Text_Area
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Preview_Text_Box;

   --  What a press on a preview's text selects by: on the lines' numbers,
   --  the margin beside them included, by line, as a number stands for its
   --  line.
   --
   --  @param Look The preview.
   --  @param Panel Its panel (Calculate_Quick_Look_Layout).
   --  @param X The point, in window pixels.
   --  @param Line_Height Text line height in pixels, not zoomed.
   --  @return By line, or by character on the text itself.
   function Preview_Unit_At
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      X           : Natural;
      Line_Height : Positive)
      return Files.Quick_Look.Selection_Unit;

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

   --  What the bottom bar of a preview's own window shows: the file's size
   --  at the left, after it how large its content is (Extent), its filetype
   --  and what became of a print job, and at the right the zoom slider with
   --  the zoom after it. A field with no room for all of its text is left
   --  out (its width 0), a print job's message taking room before the others.
   type Preview_Bottom_Bar is record
      Size_X     : Natural := 0;
      Size_Width : Natural := 0;
      Extent_X, Extent_Width     : Natural := 0;
      Filetype_X, Filetype_Width : Natural := 0;
      Message_X, Message_Width   : Natural := 0;
      Slider     : Zoom_Slider_Span;
      Zoom_X     : Natural := 0;
      Zoom_Width : Natural := 0;
   end record;

   --  Lay out the bottom bar of a preview's own window.
   --
   --  @param Look The preview shown.
   --  @param Width The window's width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The bar; no slider where nothing zooms (an item shown by its
   --    icon) or the bar has no room for it.
   function Calculate_Preview_Bottom_Bar
     (Look : Quick_Look_Snapshot; Width : Natural; Line_Height : Positive) return Preview_Bottom_Bar;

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

   --  A row of the print dialog: what it is, its value, and the buttons
   --  that go one back and one forward.
   type Print_Row_Layout is record
      Label   : Preview_Button_Box;
      Value   : Preview_Button_Box;
      Back    : Preview_Button_Box;
      Forward : Preview_Button_Box;
   end record;

   type Print_Row_Layouts is array (Files.Print_Types.Print_Row) of Print_Row_Layout;

   --  Geometry of the print dialog: its panel and title, the file's name,
   --  the rows, the page count, and its buttons at the right end. What a low
   --  window has no room for has no height.
   type Print_Dialog_Layout is record
      X, Y, Width, Height       : Natural := 0;
      Title_X, Title_Y, Title_W : Natural := 0;
      Name                      : Preview_Button_Box;
      Rows                      : Print_Row_Layouts;
      Pages                     : Preview_Button_Box;
      Print                     : Preview_Button_Box;
      Cancel                    : Preview_Button_Box;
      Close_Button              : Close_Button_Layout;
   end record;

   --  Lay out the print dialog in the middle of the window.
   --
   --  @param Layout The window's layout.
   --  @param Line_Height Text line height in pixels.
   --  @return The dialog.
   function Calculate_Print_Dialog_Layout
     (Layout : Layout_Metrics; Line_Height : Positive) return Print_Dialog_Layout;

   --  @param Place The dialog as laid out.
   --  @param X Pointer position in pixels.
   --  @param Y Pointer position in pixels.
   --  @return The control there, or No_Print_Button.
   function Print_Button_At
     (Place : Print_Dialog_Layout; X, Y : Natural) return Files.Print_Types.Print_Button_Kind;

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
      Replace_Width : Natural := 0;
      Skip_Width    : Natural := 0;
      Rename_Width  : Natural := 0;
      Cancel_Width  : Natural := 0;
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
      --  The Pause button, as tall as Cancel and beside it; Go On is as wide.
      Pause_X       : Natural := 0;
      Pause_Width   : Natural := 0;
   end record;

   --  Compute the centered paste-progress overlay geometry for a window.
   --
   --  @param Layout Overall layout metrics for the window.
   --  @param Line_Height Text line height in pixels.
   --  @param Amounts Whether the message has a third line, for the bytes copied.
   --  @return Panel, progress-bar, and Cancel-button rectangles for the overlay.
   function Calculate_Paste_Progress_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive;
      Amounts     : Boolean := False)
      return Paste_Progress_Layout;

   --  One of a preview's scroll bars, a text's (Of_Text) or a full-size
   --  image's: its track (along Track_Length from Track_X, Track_Y,
   --  Thickness across), its thumb (Thumb_Offset along the track,
   --  Thumb_Length long), and how far it scrolls that way (Maximum, in rows
   --  of text or in pixels). Turned: it begins at the track's far end. Not
   --  Visible: it fits.
   type Preview_Bar is record
      Of_Text      : Boolean := False;
      Visible      : Boolean := False;
      Track_X      : Natural := 0;
      Track_Y      : Natural := 0;
      Track_Length : Natural := 0;
      Thickness    : Natural := 0;
      Thumb_Offset : Natural := 0;
      Thumb_Length : Natural := 0;
      Maximum      : Natural := 0;
      Turned       : Boolean := False;
   end record;

   --  The bar down the right edge and the one across the bottom.
   type Preview_Bars is record
      Down   : Preview_Bar;
      Across : Preview_Bar;
   end record;

   --  Which of the preview content's own columns, from its left edge, a
   --  pointer is over. A mirrored frame places an image from the right but
   --  does not turn it round.
   --
   --  @param Panel The panel's geometry.
   --  @param X The column as hit tests take it.
   --  @return It, below 0 left of the content.
   function Preview_Column (Panel : Quick_Look_Layout; X : Natural) return Integer;

   --  Where a preview's scroll bars are, for drawing them, clicking on them
   --  and dragging their thumbs: along the panel's right and bottom edges, as
   --  every panel's bars are, outside the padding its content keeps. A text
   --  has only the one down the right.
   --
   --  @param Look The preview shown.
   --  @param Panel The panel's geometry.
   --  @param Layout The window's layout.
   --  @param Line_Height Text line height in pixels.
   --  @return The two bars; neither Visible when all of the preview shows.
   function Calculate_Preview_Bars
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Preview_Bars;

   --  Where a preview's image is drawn: at its own size its part shown,
   --  centred where it is smaller than the box less the scroll bars' room;
   --  otherwise fitted to the box, its aspect kept.
   type Preview_Image_Box is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  Where a previewed film's picture is drawn: as large as it fits the
   --  panel's content, centred, its aspect kept.
   --
   --  @param Look The preview shown.
   --  @param Panel The panel's geometry.
   --  @return The box; without a size when there is no picture, or no room.
   function Preview_Film_Place (Look : Quick_Look_Snapshot; Panel : Quick_Look_Layout) return Preview_Image_Box;

   --  Where a preview's image is drawn, and a pointer over it hits.
   --
   --  @param Look The preview shown.
   --  @param Panel The panel's geometry.
   --  @param Layout The window's layout.
   --  @return The box; without a size when there is no image.
   function Preview_Image_Place
     (Look : Quick_Look_Snapshot; Panel : Quick_Look_Layout; Layout : Layout_Metrics) return Preview_Image_Box;

   --  Where a pointer is over a preview's text: the nearest place in it, or
   --  the point on the document's page, for a pointer beside it too.
   --
   --  @param Look The preview shown.
   --  @param Panel The panel's geometry.
   --  @param Layout The window's layout.
   --  @param X The pointer in the window, in pixels.
   --  @param Y The pointer in the window, in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The spot.
   function Preview_Spot_At
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Layout      : Layout_Metrics;
      X, Y        : Natural;
      Line_Height : Positive)
      return Files.Quick_Look.Text_Spot;

   --  How thick a preview's scroll bars are: the room a full-size image
   --  leaves them at its right and bottom.
   --
   --  @param Layout The window's layout.
   --  @return The bars' thickness in pixels.
   function Preview_Scrollbar_Width (Layout : Layout_Metrics) return Natural;

end Files.Rendering.Layouts.Dialogs;

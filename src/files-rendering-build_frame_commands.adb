with Ada.Containers.Vectors;
with Files.Rendering.Layouts.Tree;
with Files.Rendering.Layouts.Dialogs;
with Files.Extension_Labels;
with Guikit.List_Panel;

separate (Files.Rendering)
   function Build_Frame_Commands
     (Snapshot    : View_Snapshot;
      Build       : Natural;
      Row_Texts   : in out Row_Text_Cache;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive;
      Pointer     : Pointer_State := No_Pointer)
      return Frame_Commands
   is
      --  The draw model the frame is made of, for this body and its subunits.
      use Guikit.Draw;
      use Files.Rendering.Layouts.Dialogs;

      --  The pointer's parts by their own names, as the drawing reads them.
      Hover_X         : Natural renames Pointer.Hover_X;
      Hover_Y         : Natural renames Pointer.Hover_Y;
      --  Whether the pointer hovers or presses what is drawn now. An open
      --  input-owning overlay (Any_Overlay_Open) takes the pointer, so the
      --  window under it is drawn with neither (bar the button toggling the
      --  overlay on top, Toggles_Topmost_Overlay); Release_Pointer hands both to the overlay drawn above it.
      Has_Hover       : Boolean := Pointer.Has_Hover and then not Any_Overlay_Open (Snapshot);
      Has_Press       : Boolean := Pointer.Pressed and then not Any_Overlay_Open (Snapshot);
      Press_X         : Natural renames Pointer.Press_X;
      Press_Y         : Natural renames Pointer.Press_Y;
      Drag_Item_Index : Natural renames Pointer.Drag_Item_Index;
      Has_Drag        : Boolean renames Pointer.Dragging;
      Marquee_Active  : Boolean renames Pointer.Marquee_Active;
      Marquee_X       : Natural renames Pointer.Marquee_X;
      Marquee_Y       : Natural renames Pointer.Marquee_Y;
      Marquee_W       : Natural renames Pointer.Marquee_W;
      Marquee_H       : Natural renames Pointer.Marquee_H;

      Result        : Frame_Commands;

      --  Where each extension badge went, in the order drawn: its tab in
      --  Result.Overlay_Rectangles and its letters in Result.Icons; and each
      --  git mark, which is a picture alone (Rect = 0).
      type Badge_Place is record
         Rect : Natural;
         Icon : Positive;
      end record;
      package Badge_Vectors is new Ada.Containers.Vectors (Positive, Badge_Place);
      Badges        : Badge_Vectors.Vector;
      --  The frame's regions, laid out once; each by its own name below.
      Frame         : constant Files.Rendering.Layouts.Frame_Layout :=
        Files.Rendering.Layouts.Calculate_Frame_Layout (Snapshot, Width, Height, Line_Height);
      Layout        : Layout_Metrics renames Frame.Layout;
      Main_View     : Main_View_Layout renames Frame.Main_View;
      Toolbar       : Guikit.Layout.Toolbar_Layout renames Frame.Toolbar;
      Bottom        : Guikit.Layout.Bottom_Bar_Layout renames Frame.Bottom;
      Root_Selector : Root_Selector_Layout renames Frame.Root_Selector;
      Tree_Panel    : Tree_Panel_Layout renames Frame.Tree_Panel;
      Info_Pane     : Info_Pane_Layout renames Frame.Info_Pane;
      Toolbar_Input_Y      : Natural renames Frame.Toolbar_Input_Y;
      Toolbar_Input_H      : Natural renames Frame.Toolbar_Input_H;
      Toolbar_Input_Text_Y : Natural renames Frame.Toolbar_Input_Text_Y;
      Toolbar_Input_Text_H : Natural renames Frame.Toolbar_Input_Text_H;
      Bottom_Y             : Natural renames Frame.Bottom_Y;
      Bottom_Content_Y     : Natural renames Frame.Bottom_Content_Y;
      Bottom_Content_H     : Natural renames Frame.Bottom_Content_H;

      --  The per-row layouts: items, root-selector rows, breadcrumbs and tree rows.
      --  The item cells on screen only: a frame over a large folder neither
      --  lays out nor walks the items scrolled out of view.
      Items         : constant Placed_Item_Layout :=
        Place_Item_Layout (Snapshot, Layout, Line_Height);
      Root_Rows     : constant Root_Path_Layout_Vectors.Vector :=
        Calculate_Root_Path_Layout (Snapshot, Root_Selector);
      Breadcrumb_Rows : constant Breadcrumb_Segment_Layout_Vectors.Vector :=
        Calculate_Breadcrumb_Layout (Snapshot, Width, Line_Height);
      Tree_Rows_Layout : constant Layouts.Tree.Tree_Row_Layout_Vectors.Vector :=
        Layouts.Tree.Calculate_Tree_Row_Layout (Snapshot, Tree_Panel, Line_Height);

      --  How much of a run starting at Start lies inside [0, Limit).
      function Clipped_Size (Start, Size, Limit : Natural) return Natural renames Guikit.Widgets.Clipped_Size;

      --  One rectangle into Target, clipped to the window; nothing when
      --  none of it is inside.
      procedure Append_Rect
        (Target : in out Rectangle_Command_Vectors.Vector;
         X      : Natural;
         Y      : Natural;
         Rect_W : Natural;
         Rect_H : Natural;
         Color  : Render_Color) is separate;

      procedure Add_Rect (X, Y, Rect_W, Rect_H : Natural; Color : Render_Color) is
      begin
         Append_Rect (Result.Rectangles, X, Y, Rect_W, Rect_H, Color);
      end Add_Rect;

      --  Where triangles are cut at the bottom: the view's end while its
      --  last, partly shown row is drawn (Draw_Cut_Row). They are drawn after
      --  every rectangle, so the bottom bar would not cover them.
      Triangles_To  : Natural := Natural'Last;

      --  A filled triangle, cut at Triangles_To; dropped when any corner is
      --  off the frame.
      procedure Add_Triangle
        (X1    : Float;
         Y1    : Float;
         X2    : Float;
         Y2    : Float;
         X3    : Float;
         Y3    : Float;
         Color : Render_Color) is separate;

      --  An icon asset's rectangles, then its triangles, drawn Size pixels
      --  square from (X, Y) on its own grid, each shape in the colour
      --  Color_Of gives its role. Snapped (Precise False) lands every edge on
      --  a whole pixel, as the listing's icons are drawn; Precise draws at
      --  sub-pixel coordinates, rectangles as triangle pairs, so a small
      --  toolbar glyph's edges read smoothly.
      procedure Add_Asset_Shapes
        (Asset    : Icon_Asset;
         X        : Natural;
         Y        : Natural;
         Size     : Natural;
         Precise  : Boolean;
         Color_Of : not null access function (Role : Icon_Asset_Color_Role) return Render_Color) is separate;

      --  Unit rim offsets of a five-pointed star, point-up, outer radius 1.0 and
      --  inner radius ~0.382 (a regular pentagram). Even indices are the outer
      --  tips, odd indices the inner notches. Screen Y grows downward, so the
      --  first point (0, -1) is the top tip.
      type Star_Rim_Offset is record
         DX : Float;
         DY : Float;
      end record;
      Star_Rim : constant array (0 .. 9) of Star_Rim_Offset :=
        [(0.0, -1.0),
         (0.2245, -0.3090),
         (0.9511, -0.3090),
         (0.3633, 0.1180),
         (0.5878, 0.8090),
         (0.0, 0.3820),
         (-0.5878, 0.8090),
         (-0.3633, 0.1180),
         (-0.9511, -0.3090),
         (-0.2245, -0.3090)];

      --  Draw a filled five-pointed star as a fan of ten triangles from the
      --  centre out to each adjacent pair of rim points.
      procedure Add_Star_Fill
        (Center_X : Float;
         Center_Y : Float;
         Radius   : Float;
         Color    : Render_Color) is separate;

      --  Draw a straight segment of a given width as two triangles.
      procedure Add_Thick_Segment
        (X1    : Float;
         Y1    : Float;
         X2    : Float;
         Y2    : Float;
         Width : Float;
         Color : Render_Color) is separate;

      --  Draw the outline of a five-pointed star by stroking its ten edges.
      procedure Add_Star_Outline
        (Center_X : Float;
         Center_Y : Float;
         Radius   : Float;
         Width    : Float;
         Color    : Render_Color) is separate;

      --  The first overlay rectangle of the panels drawn over the views
      --  (menus, pickers, the tree): those after the views' own.
      Panels_From   : Positive := 1;

      --  Drop the extension badges a panel covers. A badge's letters are an
      --  overlay icon, and the overlay icons are composited after every
      --  overlay rectangle, so they showed through a menu opened over them.
      --  The see-through rectangles (shadows, the backdrop) cover nothing.
      procedure Hide_Covered_Badges is separate;

      --  What is drawn into the overlay from here on covers what is in it.
      procedure Begin_Overlay_Level is separate;

      procedure Add_Overlay_Rect (X, Y, Rect_W, Rect_H : Natural; Color : Render_Color) is
      begin
         Append_Rect (Result.Overlay_Rectangles, X, Y, Rect_W, Rect_H, Color);
      end Add_Overlay_Rect;

      --  The item name as displayed in the grid. With Show_Extensions off, a
      --  file's trailing extension is dropped for display only (rename, search
      --  and accessibility keep the real name). Directories are never changed,
      --  and a name that is only a leading-dot extension -- e.g. ".bashrc" --
      --  keeps its full name, since the dot is not a separator there.
      function Displayed_Name (Item : Item_Snapshot) return UString is separate;

      --  Text cut to Capacity columns with an ellipsis: guikit's one
      --  truncation rule, which every component shares.
      function Fitted_Text_For (Text : UString; Capacity : Natural) return UString renames Guikit.Widgets.Fitted_Text;

      --  One text command into Target, its box clipped to the window and
      --  its text fitted to the box when Fit says so; Mirror_Glyph marks a
      --  one-way symbol a mirrored frame draws as its mirror image.
      procedure Append_Text
        (Target : in out Text_Command_Vectors.Vector;
         X      : Natural;
         Y      : Natural;
         Text_W : Natural;
         Text_H : Natural;
         Text   : UString;
         Color  : Render_Color;
         Fit    : Boolean;
         Scale_To_Box : Boolean;
         Italic : Boolean;
         Mirror_Glyph : Boolean := False;
         Cut_Columns  : Natural := Guikit.Draw.Auto_Cut)
 is separate;

      --  Main-layer text. Every overlay panel is drawn in the overlay layer,
      --  composited after all of the main layer, so a panel covers the text
      --  under it without the text having to be left out.
      procedure Add_Text
        (X      : Natural;
         Y      : Natural;
         Text_W : Natural;
         Text_H : Natural;
         Text   : UString;
         Color  : Render_Color := Text_Color;
         Fit    : Boolean := False;
         Scale_To_Box : Boolean := False;
         Italic : Boolean := False;
         Mirror_Glyph : Boolean := False;
         Cut_Columns  : Natural := Guikit.Draw.Auto_Cut) is separate;

      procedure Add_Overlay_Text
        (X      : Natural;
         Y      : Natural;
         Text_W : Natural;
         Text_H : Natural;
         Text   : UString;
         Color  : Render_Color := Text_Color;
         Fit    : Boolean := False;
         Italic : Boolean := False) is separate;

      procedure Add_Tooltip_Text
        (X        : Natural;
         Y        : Natural;
         Tip_W    : Natural;
         Tip_H    : Natural;
         Text     : UString);

      function Command_Tooltip_Text
        (Command : Files.Commands.Command_Id)
         return UString
 is separate;

      procedure Add_Command_Tooltip
        (X       : Natural;
         Y       : Natural;
         Tip_W   : Natural;
         Tip_H   : Natural;
         Command : Files.Commands.Command_Id) is separate;

      procedure Add_Tooltip_Text
        (X        : Natural;
         Y        : Natural;
         Tip_W    : Natural;
         Tip_H    : Natural;
         Text     : UString) is separate;

      procedure Add_Tooltip (X, Y, Tip_W, Tip_H : Natural; Text_Key : String) is
      begin
         Add_Tooltip_Text (X, Y, Tip_W, Tip_H, To_Unbounded_String (Files.Localization.Text (Text_Key)));
      end Add_Tooltip;

      procedure Add_Accessibility_Node
        (Role        : Accessibility_Role;
         X           : Natural;
         Y           : Natural;
         Node_W      : Natural;
         Node_H      : Natural;
         Name        : UString;
         Description : UString := Null_Unbounded_String;
         Enabled     : Boolean := True;
         Selected    : Boolean := False;
         Focused     : Boolean := False)
 is separate;

      procedure Add_Dialog_Hit
        (Kind   : Dialog_Hit_Kind;
         X      : Natural;
         Y      : Natural;
         Hit_W  : Natural;
         Hit_H  : Natural) is separate;

      function Localized (Key : String) return UString is
      begin
         return To_Unbounded_String (Files.Localization.Text (Key));
      end Localized;

      function Path_Input_Accessible_Description return UString is separate;

      function Contains_Point
        (X        : Natural;
         Y        : Natural;
         Box_W    : Natural;
         Box_H    : Natural;
         Point_X  : Natural;
         Point_Y  : Natural)
         return Boolean renames Contains_Rectangle_Point;

      --  The tooltip of the region recorded last under the point: regions are
      --  recorded in drawing order, so, like Hit.Topmost_Hit_At, the one drawn
      --  on top wins where two overlap.
      function Tooltip_At
        (Point_X : Natural;
         Point_Y : Natural)
         return UString is separate;

      --  Whether Command's button toggles the overlay on top: the one control
      --  under an open overlay whose click still reaches it (and closes it),
      --  so it is drawn with the pointer's hover and press (Live).
      function Toggles_Topmost_Overlay (Command : Files.Commands.Command_Id) return Boolean is separate;

      --  Whether the pointer hovers over the box at X, Y.
      function Is_Hovered (X, Y, Box_W, Box_H : Natural) return Boolean is
        (Has_Hover and then Contains_Point (X, Y, Box_W, Box_H, Hover_X, Hover_Y));
      function Is_Pressed
        (X     : Natural;
         Y     : Natural;
         Box_W : Natural;
         Box_H : Natural;
         Live  : Boolean := False)
         return Boolean is separate;

      procedure Add_Border
        (X        : Natural;
         Y        : Natural;
         Border_W : Natural;
         Border_H : Natural;
         Color    : Render_Color) is separate;

      --  Add_Border for the overlay layer: the four edge rects composite on top
      --  of an opaque overlay panel rather than under the main grid content.
      procedure Add_Overlay_Border
        (X        : Natural;
         Y        : Natural;
         Border_W : Natural;
         Border_H : Natural;
         Color    : Render_Color) is separate;

      --  Draw an editable input field's box chrome (background fill plus a
      --  one-pixel border) into the base rectangle layer. The field text,
      --  caret, focus ring and any adornments stay with the caller.
      procedure Add_Input_Field
        (X            : Natural;
         Y            : Natural;
         Field_W      : Natural;
         Field_H      : Natural;
         Valid        : Boolean := True) is separate;

      --  A drop shadow in the overlay layer, so an overlay panel's shadow
      --  composites on top of the main grid content like the panel itself.
      procedure Add_Overlay_Drop_Shadow
        (X        : Natural;
         Y        : Natural;
         Shadow_W : Natural;
         Shadow_H : Natural) is separate;

      procedure Add_Scrollbar
        (Track_X  : Natural;
         Track_Y  : Natural;
         Track_W  : Natural;
         Track_H  : Natural;
         Thumb_Y  : Natural;
         Thumb_H  : Natural) is separate;

      --  Draw a panel's top-right close (X) button plus its Role_Button
      --  accessibility node. A panel drawn over the view (Overlay: the root
      --  selector, Quick Look, the label picker, the paste dialogs, the tree
      --  as a folder pick) draws it in the overlay layer, above its body; a
      --  docked panel in the base layer. Btn is the panel layout's own
      --  Close_Button, which the click hit-test reads too.
      --  A text button: guikit's standard one, on the overlay layer, and its
      --  accessibility node. Every text button a frame draws is this one
      --  (the folder tree's are the same, through Guikit.Menu_Tree).
      procedure Add_Text_Button
        (X, Y, Width, Height : Natural;
         Label_Key           : String;
         On                  : Boolean := False;
         Enabled             : Boolean := True;
         Overlay             : Boolean := True;
         Caption             : String := "") is separate;

      procedure Draw_Close_Button
        (Btn     : Close_Button_Layout;
         Overlay : Boolean)
 is separate;

      --  The window under a modal panel, which owns input while open: the
      --  inactive view leaves the accessibility frame and the whole window
      --  is dimmed, in the overlay layer.
      procedure Draw_Modal_Backdrop is separate;

      --  The chrome of a modal overlay panel, which owns input while open: the inactive view leaves the
      --  accessibility frame, a Backdrop dims the window, then its shadow, Fill, border and accessibility node.
      procedure Draw_Modal_Chrome
        (X, Y, Panel_W, Panel_H : Natural;
         Role                   : Accessibility_Role;
         Name                   : UString;
         Description            : UString := Null_Unbounded_String;
         Backdrop               : Boolean := False)
 is separate;

      procedure Add_Hover_Tooltip is separate;

      function Icon_Theme_Name return String is (Files.Icon_Themes.Image (Snapshot.Icon_Theme));

      --  The command placing the bundled icon Icon_Name, Size pixels square
      --  from (X, Y): no thumbnail, drawn at its own size, in the overlay
      --  layer when Overlay. A caller sets what else it draws by (a colour,
      --  a class).
      function Asset_Icon_Command
        (Icon_Name : String;
         X, Y      : Natural;
         Size      : Natural;
         Overlay   : Boolean)
         return Icon_Command is
        (X                => X,
         Y                => Y,
         Size             => Size,
         Icon_Id          => To_Unbounded_String (Icon_Name),
         Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
         Thumbnail_Width  => 0,
         Thumbnail_Height => 0,
         Thumbnail_Pixels => Guikit.Shared_Bytes.Empty,
         Overlay          => Overlay,
         Draw_Width       => 0,
         Draw_Height      => 0,
         others           => <>);

      procedure Add_Toolbar_Asset_Icon
        (Id      : Files.Commands.Registered_Command_Id;
         X       : Natural;
         Y       : Natural;
         Size    : Natural;
         Enabled : Boolean;
         Overlay : Boolean := False)
 is separate;

      procedure Add_Toolbar_Drive_Icon
        (X       : Natural;
         Y       : Natural;
         Size    : Natural;
         Enabled : Boolean)
 is separate;

      --  A toolbar's button, the window's or a preview's (Overlay on a panel
      --  over the view): its hover, pressed or On state, icon, tooltip and
      --  accessibility node. Group_* widen the pad beside a group's boundary.
      --  Name_Key names it, where its command's own name and tooltip do not.
      procedure Draw_Toolbar_Button
        (Command      : Files.Commands.Registered_Command_Id;
         X, Y         : Natural;
         Button_W     : Natural;
         Button_H     : Natural;
         Group_Before : Boolean := False;
         Group_After  : Boolean := False;
         Enabled      : Boolean := True;
         On           : Boolean := False;
         Live         : Boolean := False;
         Overlay      : Boolean := False;
         Name_Key     : String := "") is separate;

      procedure Add_Caret
        (Region  : Files.Rendering.Layouts.Field_Text_Region;
         Y       : Natural;
         Field_H : Natural;
         Caret_X : Natural)
 is separate;

      function Icon_Color (Kind : Files.Types.Item_Kind) return Render_Color is separate;

      --  Command with the colours the backend is to rasterize the asset
      --  Icon_Name in: a folder in the theme's folder colours, as the vector
      --  layer draws one, every other asset in the neutral defaults (the
      --  backend knows no icon names, so files says which is which). The
      --  tile is keyed by these colours, so a theme change rasterizes fresh
      --  folder tiles.
      function Atlas_Colored (Command : Icon_Command; Icon_Name : String) return Icon_Command is
        (if Icon_Name in "folder" | "folder-empty" then
           (Command with delta
              Base_Color   => Guikit.Draw.Icon_Rgb_For (Icon_Folder_Color, Snapshot.Theme_Palette),
              Accent_Color => Guikit.Draw.Icon_Rgb_For (Icon_Folder_Back_Color, Snapshot.Theme_Palette),
              Border_Color => Guikit.Draw.Icon_Rgb_For (Icon_Folder_Paper_Color, Snapshot.Theme_Palette))
         else Command);

      --  A favorite's star in the middle of its icon (Size pixels square from
      --  X, Y), across and down: a bitmap no wider than its ink, half as high
      --  as the icon, so that its own middle is the icon's. Above a thumbnail
      --  too, as an icon added after it; Overlay for an icon of a popup.
      procedure Add_Favorite_Star (X, Y, Size : Natural; Overlay : Boolean := False) is separate;

      --  The bundled icon Icon_Name, Size pixels square from (X, Y), in the
      --  overlay layer: an atlas tile rasterized from its definition, as a
      --  drag preview's icon is, so it sits above the popup it is drawn in.
      procedure Add_Overlay_Asset_Icon
        (Icon_Name : String;
         X         : Natural;
         Y         : Natural;
         Size      : Natural)
 is separate;

      procedure Add_Icon
        (Item : Item_Snapshot;
         X    : Natural;
         Y    : Natural;
         Size : Natural;
         Use_Thumbnail : Boolean := False;
         Overlay       : Boolean := False;
         Thumbnail_Room : Natural := 0)
 is separate;

      procedure Add_Button
        (X        : Natural;
         Button_W : Natural;
         Selected : Boolean;
         Hovered  : Boolean := False;
         Pressed  : Boolean := False;
         Enabled  : Boolean := True)
 is separate;

      function Command_Color (Id : Files.Commands.Registered_Command_Id) return Render_Color is
      begin
         return (if Snapshot.Command_Enabled (Id) then Text_Color else Disabled_Text_Color);
      end Command_Color;

      --  One row of an overlay list (the sort menu, the root selector): the
      --  box the pointer hovers and presses and its accessibility node
      --  covers, what it says, and its state.
      type Overlay_List_Row is record
         X, Y, Row_W, Row_H : Natural := 0;
         Label       : UString;
         Description : UString;
         Selected    : Boolean := False;
         Enabled     : Boolean := True;
         --  The keyboard's highlight, shown on a disabled row too.
         Highlighted : Boolean := False;
         Focused     : Boolean := False;
      end record;

      package Overlay_List_Row_Vectors is new Ada.Containers.Vectors (Positive, Overlay_List_Row);

      --  An overlay list's rows over its chrome: their backgrounds and labels
      --  (Guikit.List_Panel) in the region the rows fill -- a pressed row
      --  pressed, a hovered or highlighted one hovered, and a disabled one
      --  neither hovered nor pressed, as in every menu -- the 1px separators
      --  between them across the region, then for each row whatever Decorate
      --  draws over it (a glyph, a tooltip) and its accessibility node. Rows
      --  are Row_Height tall; Accent is the selected row's bar (the selection
      --  colour hides it), Text_Padding the label's inset, and
      --  Leading_Icon_Width what a glyph before the label takes.
      procedure Draw_Overlay_List
        (Rows               : Overlay_List_Row_Vectors.Vector;
         Region_X, Region_Y : Natural;
         Region_W, Region_H : Natural;
         Row_Height         : Natural;
         Accent             : Render_Color;
         Leading_Icon_Width : Natural := 0;
         Decorate           : access procedure (Index : Positive) := null)
 is separate;

      --  The root selector, context menu and paste dialogs.
      procedure Draw_Overlay_Commands is separate;

      --  The folder tree beside the view; over everything while it picks a
      --  destination, which blocks the rest of the window.
      procedure Draw_Tree_Panel is separate;

      --  The details column names a row's accessibility description repeats.
      Detail_Column_Labels : constant Detail_Column_Texts := Detail_Names;
      --  The window background, its panes' fills and window-level accessibility nodes.
      procedure Draw_Window_Chrome is separate;
      --  The toolbar, under the tab bar when there is one.
      procedure Draw_Toolbar is separate;
      --  The tab bar over it, while the window has more than one tab.
      procedure Draw_Tab_Bar is separate;

      --  A bottom bar's zoom slider: a thin track, filled up to the zoom, and
      --  a knob where the zoom sits; a press or drag along it sets the zoom.
      procedure Draw_Zoom_Slider
        (Slider      : Zoom_Slider_Span;
         Zoom        : Positive;
         Limits      : Zoom_Limits;
         Name_Key    : String;
         Tooltip_Key : String) is separate;

      --  The bottom bar.
      procedure Draw_Bottom_Bar is separate;

      --  The main view: details header, items, marquee, drag, empty state and scrollbar.
      procedure Draw_Main_View is separate;

      --  The info pane beside the main view.
      procedure Draw_Info_Pane is separate;

      --  The Quick Look panel, the label picker and the sort menu.
      procedure Draw_Popups is separate;

      --  Give the pointer's hover and press back to what is drawn next: the
      --  overlays, which own the pointer while they are open.
      procedure Release_Pointer is
      begin
         Has_Hover := Pointer.Has_Hover;
         Has_Press := Pointer.Pressed;
      end Release_Pointer;
   begin
      --  Rows formatted for another build say another minute, locale or
      --  column set.
      if Build = 0 or else Row_Texts.Build /= Build then
         Row_Texts.Rows.Clear;
         Row_Texts.Build := Build;
      end if;
      Draw_Window_Chrome;
      Draw_Toolbar;
      Draw_Tab_Bar;
      Draw_Bottom_Bar;

      --  A film previewed in a window of its own is drawn where the view
      --  would be, and covers none of it: there is none.
      if not (Snapshot.Preview_Window and then Snapshot.Quick_Look.Open and then Snapshot.Quick_Look.Film_Width > 0)
      then
         Draw_Main_View;
         Draw_Info_Pane;
      end if;
      Panels_From := Natural (Result.Overlay_Rectangles.Length) + 1;

      --  Before the transient overlays, which cover it as they own input.
      if Snapshot.Tree_Panel_Open then
         --  Picking a destination, the tree is the overlay itself.
         if Overlay_Open (Snapshot, Files.UI_Types.Tree_Pick_Overlay) then
            Release_Pointer;
         end if;
         Draw_Tree_Panel;
      end if;
      Release_Pointer;

      --  Popups and modal panels own the pointer while they are open.  Drop
      --  tooltip regions registered by the inactive toolbar, grid, and status
      --  bar before drawing the active overlay; otherwise a tooltip from a
      --  covered control can be painted over the popup.  Overlay-specific
      --  tooltips (for example root rows) are registered afterwards by
      --  Draw_Overlay_Commands and remain available.
      if Any_Overlay_Open (Snapshot) then
         Result.Tooltips.Clear;
      end if;

      Draw_Popups;

      Draw_Overlay_Commands;

      Hide_Covered_Badges;

      Add_Hover_Tooltip;

      return Result;
   end Build_Frame_Commands;

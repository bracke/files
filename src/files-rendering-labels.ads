with Files.Preference_Types;
with Ada.Calendar;
with Ada.Strings.Unbounded;

with Files.Commands;
private with Files.Extra_Info;
with Files.Items;
with Files.Types;
with Guikit.Draw;

--  What the frame shows as text or colour, apart from where: the symbol
--  glyphs, command names, the free-space label, the info pane's fields and
--  their values, the colour a label is drawn in. Times, sizes, numbers and
--  permissions as text are Files.Rendering.Display_Text's.
--  Files.Rendering.Layouts places them and Files.Rendering.Geometry holds
--  the metrics and wrapping they are measured with. Private to
--  Files.Rendering's own units.
private package Files.Rendering.Labels is

   use Ada.Strings.Unbounded;
   use type Files.Preference_Types.Color_Label;

   --  U+00D7 MULTIPLICATION SIGN, the conventional close-affordance glyph.
   Close_Glyph_Text : constant String :=
     [Character'Val (16#C3#), Character'Val (16#97#)];

   --  U+2605 BLACK STAR: the filled favorite indicator/toggle glyph, a symbol
   --  rather than translatable text.
   Favorite_Star_Filled_Text : constant String :=
     [Character'Val (16#E2#), Character'Val (16#98#), Character'Val (16#85#)];

   --  The same star as drawn over a favorite's icon, converted once rather
   --  than once a row a frame.
   Favorite_Star_Glyph : constant UString := To_Unbounded_String (Favorite_Star_Filled_Text);

   --  Folder-tree expander glyphs: a plus/minus affordance, not translatable text.
   Tree_Expander_Collapsed_Text : constant String := "+";
   Tree_Expander_Expanded_Text  : constant String := "-";

   --  @param Id A command.
   --  @return Its localized name.
   function Command_Label (Id : Files.Commands.Command_Id) return UString;

   --  The bottom bar's name for a command: the short form where the bar has
   --  one (view modes, info toggle, sort), else its name.
   --
   --  @param Id A command.
   --  @return The label.
   function Bottom_Command_Label (Id : Files.Commands.Command_Id) return UString;

   --  @param Field A sort field.
   --  @return Its localized name.
   function Sort_Field_Label (Field : Files.Types.Sort_Field) return String;

   --  @param Ascending The sort direction.
   --  @return Its localized arrow or word.
   function Direction_Text (Ascending : Boolean) return String;

   --  @param Field The sort field.
   --  @param Ascending The sort direction.
   --  @return The sort button's label: the field and the direction.
   function Sort_Button_Label (Field : Files.Types.Sort_Field; Ascending : Boolean) return UString;

   --  @param Snapshot The view snapshot.
   --  @return The three counts alone, "visible/hidden/selected", for a bar
   --    too narrow for Count_Status_Text.
   function Compact_Count_Status_Text (Snapshot : View_Snapshot) return String;

   --  @return The legend of the compact counts, " (visible / hidden /
   --    selected)" in the status labels, for the counts' tooltip.
   function Count_Legend_Text return String;

   --  @param Snapshot The view snapshot.
   --  @return The bottom bar's info line: the error line when there is one,
   --    else Count_Status_Text.
   function Bottom_Info_Text (Snapshot : View_Snapshot) return UString;

   --  @param Snapshot The view snapshot.
   --  @return The main view's accessibility description: its view mode and
   --    the counts.
   function Main_View_Accessible_Description (Snapshot : View_Snapshot) return UString;

   --  @param Snapshot The view snapshot.
   --  @return The localization key of what the empty main view says (an
   --    empty recent list, folder or filter result), or "" when it has items.
   function Empty_State_Key (Snapshot : View_Snapshot) return String;

   --  @param Label_Key Localization key of the label.
   --  @param Available The time is known.
   --  @param Value The time.
   --  @param Now The time it is shown at (the snapshot's).
   --  @return "Label: <time>" relative to Now, or that it is unknown.
   function Labelled_Time_Text
     (Label_Key : String;
      Available : Boolean;
      Value     : Ada.Calendar.Time;
      Now       : Ada.Calendar.Time)
      return UString;

   --  @param Item A row.
   --  @return The details view's size cell: the size, or "" when unknown.
   --  @param Whole The size its share is told of, or 0 for none.
   function Detail_Size_Text (Item : Item_Snapshot; Whole : Long_Long_Integer := 0) return UString;

   --  What is known of the room an item takes up: a folder's full size, so
   --  far as it is counted, or a file's own.
   --
   --  @param Item The row.
   --  @return Its bytes, 0 when not known.
   function Space_Taken (Item : Item_Snapshot) return Long_Long_Integer is
     (if Item.Total_State not in Files.Types.Total_Not_Shown then Item.Total_Bytes
      elsif Item.Size_Available then Long_Long_Integer'Max (Item.Size, 0) else 0);

   --  The localized details column names, looked up once a frame, not once
   --  a row.
   --
   --  @return Each column's name.
   function Detail_Names return Detail_Column_Texts;

   --  @param Names The details column names (Detail_Names).
   --  @param Cells The row's cells as drawn; only the visible columns' are read.
   --  @param Order The details columns' left-to-right order.
   --  @param Visible Which details columns are shown.
   --  @param Item The row.
   --  @param Details The view is the details view.
   --  @return What a screen reader says of the row beyond its name: in the
   --    details view each shown column after the name with a value, named,
   --    in the order they are drawn; in an icon view its type.
   function Item_Accessible_Description
     (Names   : Detail_Column_Texts;
      Cells   : Detail_Column_Texts;
      Order   : Files.Preference_Types.Detail_Column_Order;
      Visible : Files.Preference_Types.Detail_Column_Visibility;
      Item    : Item_Snapshot;
      Details : Boolean)
      return UString;

   --  Whether the free-space field should render the graphical used/free bar
   --  (bar mode selected and the capacity totals are usable). When False the
   --  field falls back to the free/used text label.
   --
   --  @param Snapshot The immutable view snapshot.
   --  @return True when the field should draw the used/free bar.
   function Free_Space_Bar_Active (Snapshot : View_Snapshot) return Boolean is
     (Snapshot.Show_Space_Bar
      and then not Snapshot.Searching
      and then not Snapshot.Show_Item_Totals
      and then Snapshot.Free_Space_Known
      and then Length (Snapshot.Last_Error_Key) = 0
      and then Snapshot.Free_Space_Bytes >= 0
      and then Snapshot.Total_Space_Bytes > 0
      and then Snapshot.Total_Space_Bytes >= Snapshot.Free_Space_Bytes);

   --  The bottom-bar free-space field's text, e.g. "12 GB free", or the empty
   --  string when free space is unknown or an error line is showing. Shared by
   --  the renderer (to draw) and the hit-test (to locate the field), so both
   --  agree on where the free-space field begins.
   --
   --  @param Snapshot The immutable view snapshot.
   --  @return The free-space label text, or "" when there is no free field.
   function Free_Space_Label (Snapshot : View_Snapshot) return String;

   --  Build the ordered coalesced sections for the current multi-item selection.
   --  Each section carries one value per selected item so the layout and the
   --  renderer stay in lock-step. Intended for Selected_Info.Length >= 2.
   --
   --  @param Snapshot View snapshot holding the selected-item info blocks.
   --  @return The ordered sections, each with one display value per selected item.
   function Build_Coalesced_Info_Sections
     (Snapshot : View_Snapshot)
      return Coalesced_Section_Vectors.Vector;

   --  The sections Build_Snapshot_Into formatted, or formatted now for a
   --  snapshot assembled another way.
   --
   --  @param Snapshot The view snapshot.
   --  @return The ordered coalesced sections.
   function Coalesced_Info_Sections
     (Snapshot : View_Snapshot)
      return Coalesced_Section_Vectors.Vector is
     (if Snapshot.Info_Sections_Built then Snapshot.Info_Sections else Build_Coalesced_Info_Sections (Snapshot));

   --  A details-view time cell, or that the time is unknown: as the info
   --  pane shows a time.
   --
   --  @param Available The time is known.
   --  @param Value The time.
   --  @param Now The time it is shown at (the snapshot's).
   --  @return The text.
   function Detail_Time_Text
     (Available : Boolean;
      Value     : Ada.Calendar.Time;
      Now       : Ada.Calendar.Time)
      return UString;

   --  The fields of an item's info block. Name is the pane's heading; the
   --  remaining fields are the single-item pane's labelled sections, and their
   --  declaration order is the order those sections are drawn top to bottom.
   --  The renderer and the row count (Info_Section_Row_Count) both walk
   --  Info_Section_Field in this order, so the drawn rows and the scroll extent
   --  cannot drift apart.
   type Info_Field is
     (Info_Name,
      Info_Filetype,
      Info_Size,
      Info_Folder_Size,
      Info_Created,
      Info_Modified,
      Info_Permissions,
      Info_Owner,
      Info_Group,
      Info_Metadata_Error,
      Info_Extra,
      Info_Camera,
      Info_Lens,
      Info_Exposure,
      Info_Location,
      Info_Note,
      Info_Found,
      Info_Checksum,
      Info_Checksum_Check);

   --  The labelled sections of the single-item info pane, in drawing order.
   subtype Info_Section_Field is Info_Field range Info_Filetype .. Info_Checksum_Check;

   --  The localization key of an info section's label.
   --
   --  @param Field Info section.
   --  @return The section label's localization key.
   function Info_Field_Label_Key (Field : Info_Section_Field) return String is
     (case Field is
         when Info_Filetype       => "info.filetype",
         when Info_Size           => "info.size",
         when Info_Folder_Size    => "info.folder_size",
         when Info_Created        => "info.created",
         when Info_Modified       => "info.modified",
         when Info_Permissions    => "info.permissions",
         when Info_Owner          => "info.owner",
         when Info_Group          => "info.group",
         when Info_Metadata_Error => "info.metadata_error",
         when Info_Extra          => "info.extra",
         when Info_Camera         => "info.camera",
         when Info_Lens           => "info.lens",
         when Info_Exposure       => "info.exposure",
         when Info_Location       => "info.location",
         when Info_Note           => "info.note",
         when Info_Found          => "details.found",
         when Info_Checksum       => "info.checksum",
         when Info_Checksum_Check => "info.checksum_check");

   --  The folder a search result is in, as it is shown: from the name of the
   --  folder searched on, or its whole path when it is not below that.
   --
   --  @param Root The folder searched.
   --  @param Path The result's full path.
   --  @param Name The result's name, which ends the path.
   --  @return The folder.
   function Result_Folder (Root, Path, Name : String) return String;

   --  What a search result's tooltip says beside a view without columns:
   --  the folder it is in, and where in it something was found.
   --
   --  @param Item The result's row.
   --  @return The words; "" for an item that is no search result.
   function Result_Text (Item : Item_Snapshot) return UString;

   --  Where a content search found something, in words: the line or the page
   --  and the text around it.
   --
   --  @param Place The place.
   --  @return The words; "" when there is no such place.
   function Found_Text (Place : Files.Types.Text_Place) return UString;

   --  What a git mark means, in words.
   --
   --  @param Mark The mark.
   --  @return The words; "" for no mark.
   function Git_Mark_Text (Mark : Files.Types.Git_Mark) return UString;

   --  Found_Text for a column, which has little room: with only a few
   --  characters before what was found, so that it shows.
   --
   --  @param Place The place.
   --  @return The words; "" when there is no such place.
   function Found_Cell_Text (Place : Files.Types.Text_Place) return UString;

   --  Whether the single-item info pane shows a section for an item. Filesize
   --  is file-only (a folder shows Contents instead, once its size is known);
   --  permissions need the item's mode, owner/group its ownership, and the
   --  metadata-error row appears only when metadata actually failed.
   --
   --  @param Info The selected-item info block.
   --  @param Field Info section.
   --  @return True when the section is drawn for this item.
   function Info_Field_Shown
     (Info  : Info_Snapshot;
      Field : Info_Section_Field)
      return Boolean is
     (case Field is
         when Info_Size           => not Info.Is_Directory,
         when Info_Folder_Size    => Info.Is_Directory and then Info.Folder_Size.Available,
         when Info_Permissions    => Info.Item.Mode_Available,
         when Info_Owner
            | Info_Group          => Info.Item.Ownership_Available,
         when Info_Metadata_Error => Info.Item.Metadata_Error,
         when Info_Checksum       => Info.Checksum /= No_Checksum and then Length (Info.Checksum_Expected) = 0,
         when Info_Checksum_Check => Info.Checksum /= No_Checksum and then Length (Info.Checksum_Expected) > 0,
         when Info_Camera         => Length (Info.Item.Filetype_Extra.Photo.Camera) > 0,
         when Info_Lens           => Length (Info.Item.Filetype_Extra.Photo.Lens) > 0,
         when Info_Exposure       =>
           Info.Item.Filetype_Extra.Photo.Exposure > 0 or else Info.Item.Filetype_Extra.Photo.Aperture > 0
           or else Info.Item.Filetype_Extra.Photo.Sensitivity > 0
           or else Info.Item.Filetype_Extra.Photo.Focal_Length > 0,
         when Info_Location       => Info.Item.Filetype_Extra.Photo.Located,
         when Info_Note           => Length (Info.Note) > 0,
         when Info_Found          => Info.Item.Found.Number > 0 or else Info.Item.Found.Copies > 0,
         when Info_Filetype
            | Info_Created
            | Info_Modified
            | Info_Extra          => True);

   --  An info field's value as the pane shows it.
   --
   --  @param Info The item's info block.
   --  @param Field The field.
   --  @param Now The time relative times are shown at (the snapshot's).
   --  @return The value.
   function Info_Field_Value
     (Info  : Info_Snapshot;
      Field : Info_Field;
      Now   : Ada.Calendar.Time)
      return UString;

   --  Info_Field_Value with the extra-info sentences each on a line.
   --
   --  @param Info The item's info block.
   --  @param Field The field.
   --  @param Now The time relative times are shown at (the snapshot's).
   --  @return The value as drawn.
   function Info_Field_Display_Value
     (Info  : Info_Snapshot;
      Field : Info_Field;
      Now   : Ada.Calendar.Time)
      return UString;

   --  Placeholder shown for an item a section does not apply to. ASCII so it is
   --  always covered by the glyph atlas (the live-smoke asserts no missing glyphs).
   Coalesced_Placeholder : constant String := "-";

   --  Return the palette color role that renders a color label's swatch/dot.
   --  No_Label resolves to Muted_Text_Color; it is never drawn, so the value
   --  only keeps the mapping total.
   --
   --  @param Label Color label to resolve.
   --  @return The palette role drawn in that label's color.
   function Label_Render_Color
     (Label : Files.Preference_Types.Color_Label)
      return Guikit.Draw.Render_Color;

   --  An item's kind in a word or two: the info pane's kind field and the
   --  details view's type column -- its filetype's label, else the upper-case
   --  extension, else the plain kind ("info.kind.*").
   --
   --  @param Item The item.
   --  @param Lookup The text of a localization key; a snapshot build passes
   --    its per-rebuild cache, as most items share a handful of labels.
   --  @return The kind label.
   function Filetype_Detail
     (Item   : Files.Items.Directory_Item;
      Lookup : not null access function (Key : String) return UString)
      return UString;

   --  What the info pane says about an item's content ("info.extra.*"): its
   --  extra info in words -- a folder's count, an image's size, a text's lines
   --  and encoding, ... -- else what its kind or filetype says, else its
   --  extension.
   --
   --  @param Item The item.
   --  @return The extra line, localized.
   function Filetype_Extra
     (Item : Files.Items.Directory_Item)
      return UString;

   --  A size in pixels, "1920 × 1080".
   --
   --  @param Width Its width.
   --  @param Height Its height.
   --  @return The words; "" when either is 0.
   function Extent_Text (Width, Height : Natural) return UString;

   --  How large a preview's content is, as its window's bottom bar says it:
   --  a text's lines ("1,234 lines"), an image's own size in pixels
   --  ("1920 × 1080").
   --
   --  @param Content The preview's content.
   --  @return The words; "" while that is not known, and for any other item.
   function Preview_Extent (Content : Files.Quick_Look.Quick_Look_Content) return UString;

   --  A time in a sound as a player shows it: "3:05", "1:02:09".
   --
   --  @param Milliseconds The time.
   --  @return The text.
   function Play_Time (Milliseconds : Natural) return String;

private

   --  How a photo was taken: "1/250 s, f/2.8, ISO 400, 50 mm", with what of it
   --  is known, as cameras write it.
   --
   --  @param Photo What the photo says.
   --  @return The words; "" when it says nothing of it.
   function Exposure_Text (Photo : Files.Extra_Info.Photo_Info) return UString;

   --  Where a photo was taken, as maps take it: "55.67610, 12.56830", below
   --  0 in the south and the west.
   --
   --  @param Photo What the photo says.
   --  @return The words; "" when it does not say.
   function Location_Text (Photo : Files.Extra_Info.Photo_Info) return UString;

   --  @param Mode A view mode.
   --  @return Its localized name.
   function View_Mode_Label (Mode : Files.Preference_Types.View_Mode) return String;

   --  @param Snapshot The view snapshot.
   --  @return The labelled visible, hidden and selected counts ("12 visible
   --    3 hidden  1 selected (4 KB)"); a selection's total size carries
   --    " ..." while a folder in it is still measured.
   function Count_Status_Text (Snapshot : View_Snapshot) return UString;

   --  @param Label_Key Localization key of the label.
   --  @param Value The value.
   --  @return "Label: Value".
   function Info_Value (Label_Key : String; Value : String) return UString;

   --  What a folder's info pane says it holds: its size and item count once
   --  measured, or that it is being measured.
   --
   --  @param Info The folder's info block.
   --  @return The text.
   function Folder_Contents_Text (Info : Info_Snapshot) return UString;

   --  A time the info pane shows, or that it is unknown.
   --
   --  @param Available The time is known.
   --  @param Value The time.
   --  @param Now The time it is shown at (the snapshot's).
   --  @return The text.
   function Info_Metadata_Text
     (Available : Boolean;
      Value     : Ada.Calendar.Time;
      Now       : Ada.Calendar.Time)
      return UString;

   --  The " (<name>)" suffix appended to coalesced multi-selection values so a
   --  row shows which item it describes. A single-item pane renders the name
   --  once as its heading instead of repeating it after every value.
   --
   --  @param Info The selected-item info block.
   --  @return The parenthesised item-name suffix.
   function Info_Postfix (Info : Info_Snapshot) return String;

end Files.Rendering.Labels;

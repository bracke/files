with Ada.Strings.Fixed;
with Files.Text_Basics;
with Files.Breadcrumbs;
with Files.Name_Parts;
with Files.File_Types;
with Files.File_System_Types;
with Files.Localization;
with Files.Prompts;
with Files.Rendering.Display_Text;
with Files.Text_Case;

package body Files.Rendering.Labels is

   use Files.Rendering.Display_Text;

   function Command_Label (Id : Files.Commands.Command_Id) return UString is
     (To_Unbounded_String (Files.Localization.Text (Files.Commands.Name_Key (Id))));

   function Bottom_Command_Label (Id : Files.Commands.Command_Id) return UString is
      function Short (Key : String) return UString is (To_Unbounded_String (Files.Localization.Text (Key)));
   begin
      case Id is
         when Files.Commands.View_Command_Id =>
            for Mode in Files.Preference_Types.View_Mode loop
               if Files.Commands."=" (Files.Commands.View_Command (Mode), Id) then
                  return Short (Files.Commands.View_Short_Label_Key (Mode));
               end if;
            end loop;
            return Command_Label (Id);
         when Files.Commands.Toggle_Info_Pane_Command   => return Short ("command.info.toggle.short");
         when Files.Commands.Toggle_Sort_Menu_Command   => return Short ("command.sort.name");
         when others                                    => return Command_Label (Id);
      end case;
   end Bottom_Command_Label;

   function Sort_Field_Label (Field : Files.Types.Sort_Field) return String is
     (Files.Localization.Text (Files.Commands.Sort_Label_Key (Field)));

   function Direction_Text (Ascending : Boolean) return String is
     (Files.Localization.Text ((if Ascending then "sort.direction.ascending" else "sort.direction.descending")));

   function Sort_Button_Label (Field : Files.Types.Sort_Field; Ascending : Boolean) return UString is
     (To_Unbounded_String (Sort_Field_Label (Field) & " " & Direction_Text (Ascending)));

   function View_Mode_Label (Mode : Files.Preference_Types.View_Mode) return String is
     (Files.Localization.Text (Files.Commands.Name_Key (Files.Commands.View_Command (Mode))));

   --  An ellipsis (U+2026, as UTF-8): sizes still being counted.
   Still_Counting : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   --  The selection's combined size as the bars word it. While a selected
   --  folder is still being measured the sum is only what is counted so far
   --  and grows: nothing but the ellipsis while that is nothing ("0 B" read
   --  as the folder's size), and the sum with the ellipsis after it
   --  otherwise.
   function Selection_Total_Text (Snapshot : View_Snapshot) return String is
     (if not Snapshot.Selection_Total_Pending then Size_Text (Snapshot.Selection_Total_Bytes)
      elsif Snapshot.Selection_Total_Bytes = 0 then Still_Counting
      else Size_Text (Snapshot.Selection_Total_Bytes) & " " & Still_Counting);

   function Count_Status_Text (Snapshot : View_Snapshot) return UString is
      --  Each count and its localized word; only spaces and punctuation are
      --  literals here.
      Selected : constant String :=
        Grouped_Natural_Text (Snapshot.Selected_Count) & " " & Files.Localization.Text ("status.selected");
   begin
      return
        To_Unbounded_String
          (Grouped_Natural_Text (Snapshot.Visible_Count) & " " & Files.Localization.Text ("status.visible")
           & "  "
           & Grouped_Natural_Text (Snapshot.Hidden_Count) & " " & Files.Localization.Text ("status.hidden")
           & "  "
           & Selected
           & (if Snapshot.Selected_Count >= 1
              then " (" & Selection_Total_Text (Snapshot) & ")"
              else ""));
   end Count_Status_Text;

   --  What stands between the bare counts and between their names: a
   --  middle dot (U+00B7, as UTF-8) with a space each side. A slash made
   --  the three numbers read as a fraction or a date.
   Count_Separator : constant String := " " & Character'Val (16#C2#) & Character'Val (16#B7#) & " ";

   function Compact_Count_Status_Text (Snapshot : View_Snapshot) return String is
     (Grouped_Natural_Text (Snapshot.Visible_Count) & Count_Separator
      & Grouped_Natural_Text (Snapshot.Hidden_Count) & Count_Separator
      & Grouped_Natural_Text (Snapshot.Selected_Count));

   function Count_Legend_Text return String is
     (" ("
      & Files.Localization.Text ("status.visible") & Count_Separator
      & Files.Localization.Text ("status.hidden") & Count_Separator
      & Files.Localization.Text ("status.selected")
      & ")");

   function Bottom_Info_Text (Snapshot : View_Snapshot) return UString is
     (if Length (Snapshot.Last_Error_Key) > 0 then Snapshot.Last_Error_Text
      elsif Snapshot.Searching then To_Unbounded_String
        (Files.Localization.Text ("search.running", "count", Grouped_Natural_Text (Snapshot.Item_Count)))
      elsif Length (Snapshot.Launch_Text) > 0 then Snapshot.Launch_Text
      else Count_Status_Text (Snapshot));

   function Main_View_Accessible_Description (Snapshot : View_Snapshot) return UString is
     (To_Unbounded_String
        (Files.Localization.Text ("settings.default_view") & ": " & View_Mode_Label (Snapshot.View_Mode) & "  ")
      & Count_Status_Text (Snapshot));

   function Empty_State_Key (Snapshot : View_Snapshot) return String is
     (if Snapshot.Searching then (if Snapshot.Visible_Count = 0 then "search.running.empty" else "")
      elsif Snapshot.Item_Count = 0 and then Snapshot.In_Recent_View then "recent.empty"
      elsif Snapshot.Item_Count = 0 and then Snapshot.Search_Results_Active then "status.empty_filter"
      elsif Snapshot.Item_Count = 0 then "status.empty_directory"
      elsif Snapshot.Visible_Count = 0 and then (Length (Snapshot.Filter_Text) > 0 or else Snapshot.Search_Is_Narrowed)
      then "status.empty_filter"
      else "");

   function Info_Value (Label_Key : String; Value : String) return UString is
     (To_Unbounded_String (Files.Localization.Text (Label_Key) & ": " & Value));

   function Labelled_Time_Text
     (Label_Key : String;
      Available : Boolean;
      Value     : Ada.Calendar.Time;
      Now       : Ada.Calendar.Time)
      return UString is
     (Info_Value (Label_Key, To_String (Info_Metadata_Text (Available, Value, Now))));

   function Detail_Names return Detail_Column_Texts is
     ([Files.Preference_Types.Name_Column        => To_Unbounded_String (Files.Localization.Text ("details.name")),
       Files.Preference_Types.Modified_Column    => To_Unbounded_String (Files.Localization.Text ("details.modified")),
       Files.Preference_Types.Size_Column        => To_Unbounded_String (Files.Localization.Text ("details.size")),
       Files.Preference_Types.Filetype_Column    => To_Unbounded_String (Files.Localization.Text ("details.filetype")),
       Files.Preference_Types.Created_Column     => To_Unbounded_String (Files.Localization.Text ("details.created")),
       Files.Preference_Types.Permissions_Column =>
         To_Unbounded_String (Files.Localization.Text ("details.permissions")),
       Files.Preference_Types.Dimensions_Column  =>
         To_Unbounded_String (Files.Localization.Text ("details.dimensions")),
       Files.Preference_Types.Length_Column      => To_Unbounded_String (Files.Localization.Text ("details.length")),
       Files.Preference_Types.Artist_Column      => To_Unbounded_String (Files.Localization.Text ("details.artist")),
       Files.Preference_Types.Taken_Column       => To_Unbounded_String (Files.Localization.Text ("details.taken"))]);

   function Item_Accessible_Description
     (Names   : Detail_Column_Texts;
      Cells   : Detail_Column_Texts;
      Order   : Files.Preference_Types.Detail_Column_Order;
      Visible : Files.Preference_Types.Detail_Column_Visibility;
      Item    : Item_Snapshot;
      Details : Boolean)
      return UString
   is
      use type Files.Preference_Types.Detail_Column;
      Result : UString;
   begin
      if not Details then
         return Item.Filetype_Detail;
      end if;
      Result := Result_Text (Item);
      --  The name is the node's own name, so it is not said again.
      for Column of Order loop
         if Column /= Files.Preference_Types.Name_Column
           and then Visible (Column)
           and then Length (Cells (Column)) > 0
         then
            declare
               Field : constant String :=
                 Files.Localization.Label_Value (To_String (Names (Column)), To_String (Cells (Column)));
            begin
               Result :=
                 (if Length (Result) = 0 then To_Unbounded_String (Field)
                  else To_Unbounded_String
                    (Files.Localization.Text
                       ("accessibility.item.fields",
                        Files.Localization.Argument_List'
                          [(To_Unbounded_String ("first"), Result),
                           (To_Unbounded_String ("rest"), To_Unbounded_String (Field))])));
            end;
         end if;
      end loop;
      return Result;
   end Item_Accessible_Description;

   function Detail_Size_Text (Item : Item_Snapshot; Whole : Long_Long_Integer := 0) return UString is
      --  Size with the share of Whole it is, where one is asked for.
      function Told (Bytes : Long_Long_Integer) return String is
        (if Whole <= 0 then Display_Text.Size_Text (Bytes)
         else Files.Localization.Text
           ("space.share",
            Files.Localization.Argument_List'
              [(To_Unbounded_String ("size"), To_Unbounded_String (Display_Text.Size_Text (Bytes))),
               (To_Unbounded_String ("percent"),
                To_Unbounded_String
                  (Grouped_Natural_Text
                     (Natural (Long_Float'Rounding
                        (100.0 * Long_Float (Long_Long_Integer'Min (Bytes, Whole)) / Long_Float (Whole))))))]));
   begin
      --  A folder in the totals mode: its full size, the size so far while
      --  it is counted, a bare ellipsis before anything is known.
      case Item.Total_State is
         when Files.Types.Total_Known =>
            return To_Unbounded_String (Told (Item.Total_Bytes));
         when Files.Types.Total_Counting =>
            return To_Unbounded_String (Told (Item.Total_Bytes) & " " & Still_Counting);
         when Files.Types.Total_Waiting =>
            return To_Unbounded_String (Still_Counting);
         when Files.Types.Total_Unmeasured =>
            return Null_Unbounded_String;
         when Files.Types.Total_Not_Shown =>
            return
              (if Item.Size_Available then To_Unbounded_String (Told (Item.Size))
               else Null_Unbounded_String);
      end case;
   end Detail_Size_Text;

   function Free_Space_Label (Snapshot : View_Snapshot) return String is
   begin
      --  While a search goes on, the field is the button that stops it.
      if Snapshot.Searching then
         return Files.Localization.Text ("search.stop");
      end if;

      --  The totals mode: the size of everything listed, whatever is known
      --  of the volume.
      if Snapshot.Show_Item_Totals and then Length (Snapshot.Last_Error_Key) = 0 then
         return Files.Localization.Text
           ("status.item_totals", "size",
            (if not Snapshot.Listing_Total_Pending then Size_Text (Snapshot.Listing_Total_Bytes)
             elsif Snapshot.Listing_Total_Bytes = 0 then Still_Counting
             else Size_Text (Snapshot.Listing_Total_Bytes) & " " & Still_Counting));
      end if;

      --  Omitted when free space is unknown or an error line is showing, so the
      --  status area shows no bogus free-space field in those cases.
      if not Snapshot.Free_Space_Known
        or else Length (Snapshot.Last_Error_Key) > 0
      then
         return "";
      end if;

      --  In bar mode the field is a graphical bar, so no text is drawn (falls
      --  through to text when the totals are missing).
      if Free_Space_Bar_Active (Snapshot) then
         return "";
      end if;

      --  In used-space mode, show the difference from total capacity; fall back
      --  to free space when the total is unknown or inconsistent.
      if Snapshot.Show_Used_Space
        and then Snapshot.Total_Space_Bytes > 0
        and then Snapshot.Total_Space_Bytes >= Snapshot.Free_Space_Bytes
      then
         return Files.Localization.Text
           ("status.used_space", "size", Size_Text (Snapshot.Total_Space_Bytes - Snapshot.Free_Space_Bytes));
      end if;

      return Files.Localization.Text ("status.free_space", "size", Size_Text (Snapshot.Free_Space_Bytes));
   end Free_Space_Label;

   --  U+00D7, the multiplication sign.
   Times : constant String := Character'Val (16#C3#) & Character'Val (16#97#);

   function Play_Time (Milliseconds : Natural) return String is
      Seconds : constant Natural := Milliseconds / 1_000;
      Hours   : constant Natural := Seconds / 3_600;
      Minutes : constant Natural := Seconds / 60 mod 60;

      function Two (Value : Natural) return String is
        ((if Value < 10 then "0" else "") & Files.Text_Basics.Natural_Text (Value));
   begin
      return
        (if Hours > 0 then Files.Text_Basics.Natural_Text (Hours) & ":" & Two (Minutes)
         else Files.Text_Basics.Natural_Text (Minutes))
        & ":" & Two (Seconds mod 60);
   end Play_Time;

   --  "item" in the plural form Count takes where the locale's catalog has the
   --  plural message, else the catalog's word.
   function Items_Word (Count : Natural) return String is
      Plural : constant String := Files.Localization.Count_Text ("info.contents.items.word", Count);
   begin
      return (if Plural /= "" then Plural else Files.Localization.Text ("info.contents.items"));
   end Items_Word;

   function Extent_Text (Width, Height : Natural) return UString is
     (if Width = 0 or else Height = 0 then Null_Unbounded_String
      else To_Unbounded_String (Digits_Text (Width) & " " & Times & " " & Digits_Text (Height)));

   function Preview_Extent (Content : Files.Quick_Look.Quick_Look_Content) return UString is
   begin
      case Content.Kind is
         when Files.Quick_Look.Text_Content =>
            if Content.Holds in Files.File_System_Types.Archive_Listing then
               return To_Unbounded_String
                 (Grouped_Natural_Text (Content.Entry_Count) & (if Content.Text_Truncated then "+ " else " ")
                  & Items_Word (Content.Entry_Count));
            elsif Content.Line_Count = 0 then
               return Null_Unbounded_String;
            end if;
            return To_Unbounded_String
              (Grouped_Natural_Text (Content.Line_Count) & (if Content.Lines_Capped then "+ " else " ")
               & Files.Localization.Text
                   (if Content.Line_Count = 1 then "quick_look.line" else "quick_look.lines"));
         when Files.Quick_Look.Image_Content =>
            --  A document's page is drawn at any size: it has none of its own.
            --  Nor is a cover's size the music file's.
            if Content.Document or else Content.Embedded
              or else Content.Source_Width = 0 or else Content.Source_Height = 0
            then
               return Null_Unbounded_String;
            end if;
            return Extent_Text (Content.Source_Width, Content.Source_Height);
         when Files.Quick_Look.Info_Content =>
            return Null_Unbounded_String;
      end case;
   end Preview_Extent;

   function Folder_Contents_Text (Info : Info_Snapshot) return UString is
      Result : Unbounded_String;
   begin
      Append
        (Result,
         Files.Localization.Joined
           ("info.contents.join",
            Grouped_Natural_Text (Info.Folder_Size.File_Count) & " "
            & Items_Word (Info.Folder_Size.File_Count),
            Size_Text (Info.Folder_Size.Total_Bytes) & " " & Files.Localization.Text ("info.contents.total")));
      if Info.Folder_Size.Capped then
         Append (Result, " ");
         Append (Result, Files.Localization.Text ("info.contents.capped"));
      end if;

      return Result;
   end Folder_Contents_Text;

   function Label_Render_Color
     (Label : Files.Preference_Types.Color_Label)
      return Guikit.Draw.Render_Color is
   begin
      case Label is
         when Files.Preference_Types.No_Label => return Guikit.Draw.Muted_Text_Color;
         when Files.Preference_Types.Red      => return Guikit.Draw.Accent_Red_Color;
         when Files.Preference_Types.Orange   => return Guikit.Draw.Accent_Orange_Color;
         when Files.Preference_Types.Yellow   => return Guikit.Draw.Accent_Yellow_Color;
         when Files.Preference_Types.Green    => return Guikit.Draw.Accent_Green_Color;
         when Files.Preference_Types.Blue     => return Guikit.Draw.Accent_Blue_Color;
         when Files.Preference_Types.Purple   => return Guikit.Draw.Accent_Purple_Color;
         when Files.Preference_Types.Gray     => return Guikit.Draw.Accent_Gray_Color;
      end case;
   end Label_Render_Color;

   function Info_Metadata_Text
     (Available : Boolean;
      Value     : Ada.Calendar.Time;
      Now       : Ada.Calendar.Time)
      return UString
   is
   begin
      if not Available then
         return To_Unbounded_String (Files.Localization.Text ("status.missing_metadata"));
      end if;

      return
        To_Unbounded_String (Humanized_Time_Text (Value, Now));
   end Info_Metadata_Text;

   function Detail_Time_Text
     (Available : Boolean;
      Value     : Ada.Calendar.Time;
      Now       : Ada.Calendar.Time)
      return UString renames Info_Metadata_Text;

   function Result_Folder (Root, Path, Name : String) return String is
      --  The folder's own path: what is before the name and its separator.
      Last : constant Natural := Integer'Max (Path'First - 1, Path'Last - Name'Length - 1);
      Leaf : constant String := Files.Name_Parts.Leaf_Of (Root);
   begin
      if Leaf = "" or else Last < Path'First + Root'Length - 1
        or else Path (Path'First .. Path'First + Root'Length - 1) /= Root
      then
         return Path (Path'First .. Last);
      end if;
      return Leaf & Path (Path'First + Root'Length .. Last);
   end Result_Folder;

   function Result_Text (Item : Item_Snapshot) return UString is
     (if Length (Item.Folder) = 0 then Found_Text (Item.Found)
      elsif Item.Found.Number = 0 and then Item.Found.Copies = 0 then Item.Folder
      else To_Unbounded_String
        (Files.Localization.Text
           ("accessibility.item.fields",
            Files.Localization.Argument_List'
              [(To_Unbounded_String ("first"), Item.Folder),
               (To_Unbounded_String ("rest"), Found_Text (Item.Found))])));

   function Git_Mark_Text (Mark : Files.Types.Git_Mark) return UString is
     (case Mark is
         when Files.Types.No_Git_Mark    => Null_Unbounded_String,
         when Files.Types.Git_Ignored    => To_Unbounded_String (Files.Localization.Text ("git.mark.ignored")),
         when Files.Types.Git_Untracked  => To_Unbounded_String (Files.Localization.Text ("git.mark.untracked")),
         when Files.Types.Git_Added      => To_Unbounded_String (Files.Localization.Text ("git.mark.added")),
         when Files.Types.Git_Modified   => To_Unbounded_String (Files.Localization.Text ("git.mark.modified")),
         when Files.Types.Git_Conflicted => To_Unbounded_String (Files.Localization.Text ("git.mark.conflicted")));

   function Found_Text (Place : Files.Types.Text_Place) return UString is
     (if Place.Copies > 0 then To_Unbounded_String
        (Files.Localization.Text
           ("search.found.copies",
            Files.Localization.Argument_List'
              [(To_Unbounded_String ("number"), To_Unbounded_String (Grouped_Natural_Text (Place.Group))),
               (To_Unbounded_String ("count"), To_Unbounded_String (Grouped_Natural_Text (Place.Copies)))]))
      elsif Place.Number = 0 then Null_Unbounded_String
      elsif Place.Unnumbered then Place.Around
      else To_Unbounded_String
        (Files.Localization.Text
           ((if Place.On_Page then "search.found.page" else "search.found.line"),
            Files.Localization.Argument_List'
              [(To_Unbounded_String ("number"), To_Unbounded_String (Grouped_Natural_Text (Place.Number))),
               (To_Unbounded_String ("text"), Place.Around)])));

   function Found_Cell_Text (Place : Files.Types.Text_Place) return UString is
      --  The most bytes kept before what was found.
      Kept   : constant := 10;
      Around : constant String := To_String (Place.Around);
      Match  : constant String := To_String (Place.Match);
      At_Pos : constant Natural := (if Match = "" then 0 else Ada.Strings.Fixed.Index (Around, Match));
      From   : Positive;
   begin
      if At_Pos <= Kept + 1 then
         return Found_Text (Place);
      end if;
      From := At_Pos - Kept;
      declare
         --  From a word's start, where one is that near.
         Gap : constant Natural := Ada.Strings.Fixed.Index (Around (From .. At_Pos - 1), " ");
      begin
         if Gap > 0 then
            From := Gap + 1;
         end if;
      end;
      while From < At_Pos and then Around (From) in Character'Val (16#80#) .. Character'Val (16#BF#) loop
         --  Inside a character.
         From := From + 1;
      end loop;
      return Found_Text
        ((Place with delta
            Around => To_Unbounded_String (Files.Breadcrumbs.Ellipsis_Label & Around (From .. Around'Last))));
   end Found_Cell_Text;

   function Exposure_Text (Photo : Files.Extra_Info.Photo_Info) return UString is
      Result : UString;

      --  One more, Key's words with Value in them.
      procedure Say (Key, Value : String) is
      begin
         Append
           (Result, (if Length (Result) = 0 then "" else ", ") & Files.Localization.Text (Key, "value", Value));
      end Say;

      --  Value in units of 1 / Unit, with the decimals it needs.
      function Decimal (Value : Long_Long_Integer; Unit : Positive) return String is
         Rest  : constant Long_Long_Integer := Value mod Long_Long_Integer (Unit);
         Image : constant String := Long_Long_Integer'Image (Long_Long_Integer (Unit) + Rest);
         Last  : Natural := Image'Last;
         Whole : constant String := Long_Long_Integer'Image (Value / Long_Long_Integer (Unit));
      begin
         --  The unit's own 1 in front keeps the zeros after the point.
         while Last > Image'First + 1 and then Image (Last) = '0' loop
            Last := Last - 1;
         end loop;
         return
           Whole (Whole'First + 1 .. Whole'Last)
           & (if Rest = 0 then "" else "." & Image (Image'First + 2 .. Last));
      end Decimal;
   begin
      if Photo.Exposure > 0 then
         --  Up to a third of a second as the part of one that it is.
         Say
           ("info.exposure.time",
            (if Photo.Exposure <= 350_000
             then "1/" & Decimal ((1_000_000 + Photo.Exposure / 2) / Photo.Exposure, 1)
             else Decimal ((Photo.Exposure + 50_000) / 100_000, 10)));
      end if;
      if Photo.Aperture > 0 then
         Say ("info.exposure.aperture", Decimal (Long_Long_Integer (Photo.Aperture), 100));
      end if;
      if Photo.Sensitivity > 0 then
         Say ("info.exposure.sensitivity", Decimal (Long_Long_Integer (Photo.Sensitivity), 1));
      end if;
      if Photo.Focal_Length > 0 then
         Say ("info.exposure.focal_length", Decimal (Long_Long_Integer (Photo.Focal_Length), 10));
      end if;
      return Result;
   end Exposure_Text;

   function Location_Text (Photo : Files.Extra_Info.Photo_Info) return UString is

      --  Millionths of a degree with five decimals, a metre's worth.
      function Degrees_Text (Value : Integer) return String is
         Rounded : constant Natural := (abs Value + 5) / 10;
         Image   : constant String := Natural'Image (100_000 + Rounded mod 100_000);
         Whole   : constant String := Natural'Image (Rounded / 100_000);
      begin
         return
           (if Value < 0 and then Rounded > 0 then "-" else "")
           & Whole (Whole'First + 1 .. Whole'Last) & "." & Image (Image'First + 2 .. Image'Last);
      end Degrees_Text;
   begin
      return
        (if Photo.Located
         then To_Unbounded_String (Degrees_Text (Photo.Latitude) & ", " & Degrees_Text (Photo.Longitude))
         else Null_Unbounded_String);
   end Location_Text;

   function Info_Field_Value
     (Info  : Info_Snapshot;
      Field : Info_Field;
      Now   : Ada.Calendar.Time)
      return UString
   is
   begin
      case Field is
         when Info_Name =>
            return Info.Item.Name;
         when Info_Filetype =>
            return Info.Filetype_Detail;
         when Info_Size =>
            return
              (if Info.Item.Size_Available
               then To_Unbounded_String (Size_Text (Info.Item.Size))
               else To_Unbounded_String (Files.Localization.Text ("status.missing_metadata")));
         when Info_Folder_Size =>
            return Folder_Contents_Text (Info);
         when Info_Created =>
            return Info_Metadata_Text (Info.Item.Creation_Available, Info.Item.Creation_Time, Now);
         when Info_Modified =>
            return Info_Metadata_Text (Info.Item.Modified_Available, Info.Item.Modified_Time, Now);
         when Info_Permissions =>
            return
              (if Length (Info.Item.Permissions) = 0
               then To_Unbounded_String (Files.Localization.Text ("status.missing_metadata"))
               else To_Unbounded_String (Permission_Text (To_String (Info.Item.Permissions))));
         when Info_Metadata_Error =>
            return
              (if Info.Item.Metadata_Error
               then To_Unbounded_String (Files.Localization.Text (To_String (Info.Item.Error_Key)))
               else To_Unbounded_String (Files.Localization.Text ("status.missing_metadata")));
         when Info_Extra =>
            return Info.Filetype_Extra;
         when Info_Camera =>
            return Info.Item.Filetype_Extra.Photo.Camera;
         when Info_Lens =>
            return Info.Item.Filetype_Extra.Photo.Lens;
         when Info_Exposure =>
            return Exposure_Text (Info.Item.Filetype_Extra.Photo);
         when Info_Location =>
            return Location_Text (Info.Item.Filetype_Extra.Photo);
         when Info_Note =>
            return Info.Note;
         when Info_Found =>
            return Found_Text (Info.Item.Found);
         when Info_Checksum =>
            return
              (case Info.Checksum is
                  when Checksum_Read => Info.Checksum_Hex,
                  when Checksum_Reading => To_Unbounded_String (Files.Localization.Text ("info.checksum.reading")),
                  when Checksum_Unreadable | No_Checksum =>
                     To_Unbounded_String (Files.Localization.Text ("info.checksum.unreadable")));
         when Info_Checksum_Check =>
            return
              To_Unbounded_String
                (case Info.Checksum is
                    when Checksum_Reading => Files.Localization.Text ("info.checksum.reading"),
                    when Checksum_Unreadable | No_Checksum => Files.Localization.Text ("info.checksum.unreadable"),
                    when Checksum_Read =>
                      Files.Localization.Text
                        ((if Info.Checksum_Hex = Info.Checksum_Expected then "info.checksum.match"
                          else "info.checksum.mismatch"),
                         "name", Files.Prompts.Checksum_Name (To_String (Info.Checksum_Hex))));
         when Info_Owner =>
            return
              (if Info.Owner_Editing then Info.Ownership_Buffer
               elsif Length (Info.Owner_Name) > 0 then Info.Owner_Name
               else To_Unbounded_String
                      (Files.Types.Account_Image (Info.Item.Owner_Id)));
         when Info_Group =>
            return
              (if Info.Group_Editing then Info.Ownership_Buffer
               elsif Length (Info.Group_Name) > 0 then Info.Group_Name
               else To_Unbounded_String
                      (Files.Types.Account_Image (Info.Item.Group_Id)));
      end case;
   end Info_Field_Value;

   function Info_Field_Display_Value
     (Info  : Info_Snapshot;
      Field : Info_Field;
      Now   : Ada.Calendar.Time)
      return UString
   is
      Value : constant UString := Info_Field_Value (Info, Field, Now);
   begin
      if Field /= Info_Extra then
         return Value;
      end if;

      declare
         Raw    : constant String := To_String (Value);
         Result : Unbounded_String;
         Index  : Integer := Raw'First;
      begin
         while Index <= Raw'Last loop
            if Index < Raw'Last
              and then Raw (Index) = '.'
              and then Raw (Index + 1) = ' '
            then
               Append (Result, ".");
               Append (Result, ASCII.LF);
               Index := Index + 2;
            else
               Append (Result, Raw (Index));
               Index := Index + 1;
            end if;
         end loop;

         return Result;
      end;
   end Info_Field_Display_Value;

   function Info_Postfix (Info : Info_Snapshot) return String is
   begin
      return " (" & To_String (Info.Item.Name) & ")";
   end Info_Postfix;

   function Build_Coalesced_Info_Sections
     (Snapshot : View_Snapshot)
      return Coalesced_Section_Vectors.Vector
 is separate;

   function Filetype_Detail
     (Item   : Files.Items.Directory_Item;
      Lookup : not null access function (Key : String) return UString)
      return UString
   is
      function Extension_File_Label return UString is
         Extension : constant String := Files.File_Types.Normalized_Extension_Of (To_String (Item.Name));
      begin
         if Extension = "" then
            return Lookup ("info.kind.file");
         end if;

         return
           To_Unbounded_String (Files.Text_Case.To_Upper_Ascii (Extension));
      end Extension_File_Label;
   begin
      case Item.Kind is
         when Files.Types.Directory_Item =>
            return Lookup ("info.kind.directory");
         when Files.Types.Symlink_Item =>
            return Lookup ("info.kind.symlink");
         when Files.Types.Executable_Item =>
            return Lookup ("info.kind.executable");
         when Files.Types.Regular_File_Item =>
            declare
               Key : constant String :=
                 Files.File_Types.Label_Key (Files.File_Types.Facts_For (To_String (Item.Filetype)).Label);
            begin
               if Key /= "" then
                  return Lookup (Key);
               end if;
            end;

            return Extension_File_Label;
         when Files.Types.Other_Item =>
            return Lookup ("info.kind.other");
         when Files.Types.Unknown_Item =>
            return Lookup ("info.kind.unknown");
      end case;
   end Filetype_Detail;

   function Filetype_Extra
     (Item : Files.Items.Directory_Item)
      return UString
   is
      --  The extra info in words: each kind its own pattern.
      function Detail (Extra : Files.Extra_Info.Info) return UString is
         Subject : constant String := To_String (Extra.Subject);
         Value   : constant String := To_String (Extra.Value);
         Count   : constant String :=
           Grouped_Integer_Text (Long_Long_Integer (Extra.Count))
           & (if Extra.Capped then "+" else "");

         function Fill (Key, Name, Text : String) return UString is
           (To_Unbounded_String (Files.Localization.Text ("info.extra." & Key, Name, Text)));

         function Word (Key : String) return String is (Files.Localization.Text ("info.extra." & Key));
      begin
         case Extra.Of_Kind is
            when Files.Extra_Info.None =>
               return Null_Unbounded_String;
            when Files.Extra_Info.Directory_Count =>
               return Fill ("directory.count", "count", Count);
            when Files.Extra_Info.Executable_Format =>
               return Fill ("executable.format", "format", Word ("executable.format." & Value));
            when Files.Extra_Info.Symlink_Target =>
               return Fill ("symlink.target", "target", Value);
            when Files.Extra_Info.Text_Lines =>
               declare
                  --  text and markdown say "lines"; a source names its language.
                  Key : constant String :=
                    (if Subject in "text" | "markdown" then Subject & ".lines" else Subject);
               begin
                  return Fill (Key, "lines", Count)
                    & (if Value = "" then Null_Unbounded_String
                       else " " & Fill ("encoding", "encoding", Word ("encoding." & Value)));
               end;
            when Files.Extra_Info.Image_Dimensions =>
               return Fill
                 ("image.dimensions", "dimensions",
                  Digits_Text (Extra.Width) & "x"
                  & Digits_Text (Extra.Height));
            when Files.Extra_Info.Document_Kind =>
               return To_Unbounded_String (Word ("document." & Value));
            when Files.Extra_Info.Pdf_Pages =>
               return Fill ("document.pdf.pages", "pages", Count);
            when Files.Extra_Info.Archive_Format =>
               return Fill ("archive.format", "format", Word ("archive.format." & Value));
            when Files.Extra_Info.Archive_Entries =>
               return Fill ("archive.entries", "count", Count);
            when Files.Extra_Info.Office_Entries =>
               return Fill ("office." & Subject, "count", Count);
            when Files.Extra_Info.Media_Kind =>
               return To_Unbounded_String (Word ("media." & Value));
         end case;
      end Detail;

      function Extension_Detail
        (Name : String)
         return String
      is
         Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
      begin
         if Extension = "" then
            return Files.Localization.Text ("info.extra.file");
         end if;

         return Files.Localization.Text ("info.extra.extension", "extension", Extension);
      end Extension_Detail;
   begin
      declare
         Extra_Text : constant UString := Detail (Item.Filetype_Extra);
      begin
         if Length (Extra_Text) > 0 then
            return Extra_Text;
         end if;
      end;

      case Item.Kind is
         when Files.Types.Directory_Item =>
            return To_Unbounded_String (Files.Localization.Text ("info.extra.directory"));
         when Files.Types.Symlink_Item =>
            return To_Unbounded_String (Files.Localization.Text ("info.extra.symlink"));
         when Files.Types.Executable_Item =>
            if Item.Size_Available then
               --  Grouped with the locale separator, like every other size on screen.
               return To_Unbounded_String
                 (Files.Localization.Text ("info.extra.executable.size", "size", Grouped_Integer_Text (Item.Size)));
            else
               return
                 To_Unbounded_String (Files.Localization.Text ("info.extra.executable"));
            end if;
         when Files.Types.Other_Item =>
            return To_Unbounded_String (Files.Localization.Text ("info.extra.other"));
         when Files.Types.Unknown_Item =>
            return To_Unbounded_String (Files.Localization.Text ("info.extra.unknown"));
         when Files.Types.Regular_File_Item =>
            declare
               Key : constant String :=
                 Files.File_Types.Extra_Key (Files.File_Types.Facts_For (To_String (Item.Filetype)).Extra);
            begin
               if Key /= "" then
                  return To_Unbounded_String (Files.Localization.Text (Key));
               end if;
            end;
      end case;

      return To_Unbounded_String (Extension_Detail (To_String (Item.Name)));
   end Filetype_Extra;

end Files.Rendering.Labels;

with Files.Model.Filtering;
with Files.Model.Expansion;
with Files.Items;
with Files.Root_Labels;
with Ada.Containers.Hashed_Maps;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;
with Files.Commands.Status;
with Files.Grouping;
with Files.Model.Clipboard;
with Files.Model.Context_Menu;
with Files.Model.Folder_Sizes;
with Files.Model.Listing_Totals;
with Files.Model.Media_Details;
with Files.Model.Label_Picker;
with Files.Model.Playback;
with Files.Model.Printing;
with Files.Model.Quick_Look;
with Files.Model.Rename;
with Files.Model.Root_Selector;
with Files.Model.Selection;
with Files.Model.Search_Bar;
with Files.Model.Sort_Menu;
with Files.Model.Status_Samples;
with Files.Model.Tree_Panel;
with Files.Model.Pasting;
with Files.Settings.Path_References;
with Files.Calendar_Days;
with Files.Timing;
separate (Files.Rendering)
   procedure Build_Snapshot_Into
     (Snapshot                : in out View_Snapshot;
      Model                   : Files.Model.Window_Model;
      Settings                : Files.Settings.Settings_Model;
      Now                     : Ada.Calendar.Time;
      Keep_Rows               : Boolean := False;
      Path_References_Changed : Boolean := False)
   is

      function Complete_RGBA_Image
        (Width, Height : Natural;
         Pixel_Count   : Ada.Containers.Count_Type) return Boolean
      is
         Area : Natural;
      begin
         if Width = 0 or else Height = 0
           or else Width > Natural'Last / Height
         then
            return False;
         end if;
         Area := Width * Height;
         return Area <= Natural'Last / 4
           and then Pixel_Count = Ada.Containers.Count_Type (Area * 4);
      end Complete_RGBA_Image;

      --  Kind labels looked up once per rebuild, not once per item: most
      --  items in a folder share a handful of them.
      package Text_Maps is new Ada.Containers.Indefinite_Hashed_Maps
        (Key_Type => String, Element_Type => UString, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");
      Localized : Text_Maps.Map;

      function Cached_Text (Key : String) return UString is
         Found : constant Text_Maps.Cursor := Localized.Find (Key);
      begin
         if Text_Maps.Has_Element (Found) then
            return Text_Maps.Element (Found);
         end if;
         declare
            Value : constant UString := To_Unbounded_String (Files.Localization.Text (Key));
         begin
            Localized.Insert (Key, Value);
            return Value;
         end;
      end Cached_Text;

      function Filetype_Detail
        (Item : Files.Items.Directory_Item)
         return UString is (Files.Rendering.Labels.Filetype_Detail (Item, Cached_Text'Access));

      --  The folder search results are from, "" for any other view.
      Searched_Below : constant String :=
        (if Files.Model.Filtering.Search_Results_Are_Active (Model) then Files.Model.Current_Path (Model) else "");

      --  The row an item is drawn as: what it shows of the item, and the
      --  row's own state (selection, place, rename field). Every row a build
      --  makes and the pending create row a rename patch writes again come
      --  from here, so the two cannot show an item differently.
      function Item_Row
        (Item          : Files.Items.Directory_Item;
         Paths         : Files.Settings.Path_References.Path_Index;
         Cut_Pending   : Boolean;
         Selected      : Boolean;
         Visible_Index : Natural;
         Renaming      : Boolean;
         Rename_Value  : UString;
         Rename_Cursor : Natural;
         Rename_Anchor : Natural)
         return Item_Snapshot
      is
         Full_Path : constant String := To_String (Item.Full_Path);
      begin
         return
           (Name               => Item.Name,
            Full_Path          => Item.Full_Path,
            Filetype           => Item.Filetype,
            Filetype_Detail    => Filetype_Detail (Item),
            Icon               =>
              Files.File_Types.Resolve_Icon (Item.Kind, To_String (Item.Filetype), To_String (Item.Icon_Id)),
            Kind               => Item.Kind,
            Size_Available     => Item.Size_Available,
            Size               => Item.Size,
            Creation_Available => Item.Creation_Available,
            Creation_Time      => Item.Creation_Time,
            Modified_Available => Item.Modified_Available,
            Modified_Time      => Item.Modified_Time,
            Permissions        => Item.Permissions,
            Thumbnail_Available => Item.Thumbnail_Available,
            Thumbnail_Path      => Item.Thumbnail_Path,
            Thumbnail_Width     => Item.Thumbnail_Width,
            Thumbnail_Height    => Item.Thumbnail_Height,
            Thumbnail           => (Pixels => Item.Thumbnail_Pixels),
            Metadata_Error     => Item.Metadata_Error,
            Error_Key          => Item.Error_Key,
            Selected           => Selected,
            Visible_Index      => Visible_Index,
            Cut_Pending        => Cut_Pending,
            Renaming           => Renaming,
            Rename_Value       => Rename_Value,
            Rename_Cursor      => Rename_Cursor,
            Rename_Anchor      => Rename_Anchor,
            Is_Group_Header    => False,
            Group_Label        => Null_Unbounded_String,
            Is_Favorite        => Files.Settings.Path_References.Is_Favorite (Paths, Full_Path),
            Label              => Files.Settings.Path_References.Label_Of (Paths, Full_Path),
            Git                => Item.Git,
            Depth              => Item.Depth,
            Found              => Item.Found,
            Folder             =>
              (if Searched_Below = "" then Null_Unbounded_String
               else To_Unbounded_String
                 (Files.Rendering.Labels.Result_Folder (Searched_Below, Full_Path, To_String (Item.Name)))),
            Folder_Open        =>
              Files.Types."=" (Item.Kind, Files.Types.Directory_Item)
              and then Files.Model.Expansion.Is_Expanded (Model, Full_Path),
            others             => <>);
      end Item_Row;

      procedure Copy_Fields is separate;
      procedure Snapshot_Overlays is separate;
      procedure Reuse_Rows is separate;
      procedure Patch_Renamed_Rows is separate;
      procedure Patch_Path_References is separate;
      procedure Patch_Listing_Totals is separate;
      procedure Patch_Media_Details is separate;
      procedure Snapshot_Rows is separate;
      procedure Snapshot_Selection is separate;
      procedure Snapshot_Info_Pane is separate;
   begin
      --  Start from a blank snapshot, keeping only the rows when asked: the
      --  previous header must not leak into this one.
      declare
         --  The rows and what is kept with them (Copy_Rows names them all),
         --  held across the reset.
         Saved : View_Snapshot;
         --  The tree rows this slot took, whatever the rows: Snapshot_Overlays
         --  keeps them while the tree's structure revision stands.
         Tree_Rows          : Files.Folder_Tree.Visible_Row_Vectors.Vector;
         Tree_Rows_Revision : constant Natural := Snapshot.Tree_Rows_Revision;
      begin
         Tree_Rows.Move (Snapshot.Tree_Rows);
         if Keep_Rows then
            Copy_Rows (Saved, Snapshot, Move => True);
         end if;
         Snapshot := (others => <>);
         Snapshot.Tree_Rows.Move (Tree_Rows);
         Snapshot.Tree_Rows_Revision := Tree_Rows_Revision;
         if Keep_Rows then
            Copy_Rows (Snapshot, Saved, Move => True);
         end if;
      end;
      Snapshot.Now := Files.Timing.Minute_Start (Now);
      Copy_Fields;
      Snapshot_Overlays;
      --  Kept rows whose flags already show this selection are left alone.
      if not Keep_Rows then
         Snapshot_Rows;
      else
         if Snapshot.Rows_Selection_Revision /= Files.Model.Selection_Revision (Model) then
            Reuse_Rows;
         end if;
         --  Only a rename field's text or caret moved: its rows are written
         --  again, the others stand.
         if Snapshot.Rows_Rename_Revision /= Files.Model.Rename_Revision (Model) then
            Patch_Renamed_Rows;
         end if;
         --  A star or a label moved: each row's is read again.
         if Path_References_Changed then
            Patch_Path_References;
         end if;
      end if;
      --  The folders' full sizes, read again when one arrived, the mode
      --  was switched, or the rows are new.
      if (Snapshot.Show_Item_Totals or else Snapshot.Rows_Totals_Shown)
        and then (not Keep_Rows
                  or else Snapshot.Rows_Totals_Shown /= Snapshot.Show_Item_Totals
                  or else Snapshot.Rows_Totals_Revision /= Files.Model.Listing_Totals.Revision (Model))
      then
         Patch_Listing_Totals;
      end if;
      --  What the media columns show, read again as more of it is known.
      if not Keep_Rows or else Snapshot.Rows_Media_Revision /= Files.Model.Media_Details.Revision (Model) then
         Patch_Media_Details;
      end if;
      Snapshot.Rows_Selection_Revision := Files.Model.Selection_Revision (Model);
      Snapshot.Rows_Rename_Revision := Files.Model.Rename_Revision (Model);
      Snapshot_Selection;
      declare
         --  An ownership edit shows its buffer and caret in the pane: never
         --  kept.
         Key : constant Info_Pane_Key :=
           (Built     => Files.Model.Focus (Model) /= Files.UI_Types.Focus_Ownership_Input,
            Selection => Files.Model.Selection_Revision (Model),
            Rows      => Files.Model.Rows_Revision (Model),
            Sizes     => Files.Model.Folder_Sizes.Revision (Model),
            Settings  => Files.Model.Settings_Revision (Model),
            Info      => Files.Model.Info_Revision (Model),
            Now       => Snapshot.Now,
            Open      => Snapshot.Info_Pane_Open,
            In_Trash  => Files.Model.Current_Is_Trash (Model));
      begin
         if not (Keep_Rows and then Key.Built and then Snapshot.Info_Key = Key) then
            Snapshot.Selected_Info.Clear;
            Snapshot.Info_Sections.Clear;
            Snapshot.Permissions_Editable := False;
            Snapshot.Ownership_Editable := False;
            if Snapshot.Info_Pane_Open and then Snapshot.Selected_Count > 0 then
               Snapshot_Info_Pane;
            end if;

            --  Formatted here, once a build: the frame lays the pane out and
            --  draws it on every rebuild, hover included.
            if Natural (Snapshot.Selected_Info.Length) >= 2 then
               Snapshot.Info_Sections := Build_Coalesced_Info_Sections (Snapshot);
            end if;
            Snapshot.Info_Key := Key;
         end if;
      end;
      Snapshot.Info_Sections_Built := True;
   end Build_Snapshot_Into;

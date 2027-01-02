with Ada.Strings.Fixed;
with Files.Command_Reasons;
with Files.Prompts;
with Files.File_Types;
with Ada.Containers.Hashed_Sets;
with Files.Model.Selection.Type_Ahead;
with Files.Model.Support;

package body Files.Model.Selection is

   use Files.Model.Support;
   use Ada.Strings.Unbounded;

   --  End a change of the selection: a rename follows it, and what was said
   --  for lack of a selection (a command run with nothing selected) is no
   --  longer so once something is. Any other error stays.
   procedure Finish_Selection (Model : in out Window_Model) is
   begin
      Reconcile_Rename_With_Selection (Model);
      if not Model.Selected_Item_Indexes.Is_Empty
        and then Last_Error_Key (Model)
                 = Files.Command_Reasons.Reason_Key (Files.Command_Reasons.Selection_Empty_Reason)
      then
         Set_Error (Model, "");
      end if;
   end Finish_Selection;

   --  Single-select a visible item without disturbing the type-ahead prefix.
   --  Type-ahead selection uses this so its own selection jumps do not clear the
   --  prefix it is accumulating; every other selection path goes through the
   --  public Select_Visible, which resets the prefix first.
   --
   --  @param Model Model to update.
   --  @param Visible_Index 1-based visible row to select.
   procedure Select_Visible_Internal
     (Model         : in out Window_Model;
      Visible_Index : Positive)
   is
   begin
      Touch_Selection (Model);
      Model.Selected_Item_Index := Selection_Index_Of_Visible (Model, Visible_Index);
      Model.Selected_Item_Indexes.Clear;
      Add_Selected_Index (Model, Model.Selected_Item_Index);
      Model.Info_Pane_Scroll := 0;
      Finish_Selection (Model);
      --  A changed selection invalidates any open Quick Look preview, which is
      --  bound to the item that was selected when it opened.
      Reset_Quick_Look (Model);
   end Select_Visible_Internal;

   procedure Reset_Type_Ahead
     (Model : in out Window_Model)
     renames Files.Model.Support.Reset_Type_Ahead;

   function Type_Ahead_Buffer
     (Model : Window_Model)
      return String is
     (To_String (Model.Type_Ahead_Buffer_Value));

   --  Make the item at Visible_Index the Range_Anchor (none past the end).
   procedure Note_Range_Anchor
     (Model         : in out Window_Model;
      Visible_Index : Positive) is
      In_View : constant Boolean := Natural (Visible_Index) <= Visible_Count (Model);
      Item    : constant Natural := (if In_View then Selection_Index_Of_Visible (Model, Visible_Index) else 0);
   begin
      Model.Range_Anchor_Path :=
        (if In_View
         then Visible_Item (Model, Visible_Index).Full_Path
         else Null_Unbounded_String);
      Model.Range_Anchor_Item := (if Item = Temporary_Item_Index then 0 else Item);
   end Note_Range_Anchor;

   procedure Type_Ahead_Input
     (Model   : in out Window_Model;
      Text    : String;
      Matched : out Boolean)
   is
      Current  : constant Natural := Selected_Index (Model);
      Accepted : Boolean;
      Prefix   : Unbounded_String;
      Start    : Natural;
      Target   : Natural;
   begin
      Touch_Header (Model);
      Matched := False;

      Files.Model.Selection.Type_Ahead.Extend_Prefix
        (To_String (Model.Type_Ahead_Buffer_Value), Text, Current, Accepted, Prefix, Start);
      if not Accepted then
         return;
      end if;

      Model.Type_Ahead_Buffer_Value := Prefix;

      --  The visible rows in display order, read in place from the cached
      --  map, so the matcher's index is a visible index. The create row
      --  (last, when shown) is never a type-ahead target.
      Support.Ensure_Visible_Map (Model);
      declare
         Map_Count : constant Natural := Natural (Model.Visible_Items.Length);

         function Name_At (Position : Positive) return Unbounded_String is
           (if Position <= Map_Count then Model.Items (Model.Visible_Items (Position)).Name
            else Null_Unbounded_String);
      begin
         Target :=
           Files.Model.Selection.Type_Ahead.Type_Ahead_Target
             (Map_Count + (if Temporary_Is_Visible (Model) then 1 else 0),
              Name_At'Access, To_String (Prefix), Start);
      end;
      if Target > 0 then
         Select_Visible_Internal (Model, Target);
         --  A jump by typing is a cursor move: Shift+arrow ranges from here.
         Note_Range_Anchor (Model, Target);
         Matched := True;
      end if;
   end Type_Ahead_Input;

   procedure Select_Visible
     (Model         : in out Window_Model;
      Visible_Index : Positive) is
   begin
      Touch_Selection (Model);
      Reset_Type_Ahead (Model);
      Select_Visible_Internal (Model, Visible_Index);
      Note_Range_Anchor (Model, Visible_Index);
   end Select_Visible;

   procedure Toggle_Visible_Selection
     (Model         : in out Window_Model;
      Visible_Index : Positive)
   is
      Item_Index : constant Natural := Selection_Index_Of_Visible (Model, Visible_Index);
   begin
      Touch_Selection (Model);
      Reset_Type_Ahead (Model);

      if Item_Index = 0 then
         return;
      end if;
      --  The next shift-click ranges from here, whether this selected or not.
      Note_Range_Anchor (Model, Visible_Index);
      if Selection_Contains (Model, Item_Index) then
         Remove_Selected_Index (Model, Item_Index);
         if Model.Selected_Item_Index = Item_Index then
            Model.Selected_Item_Index :=
              (if Model.Selected_Item_Indexes.Is_Empty
               then 0
               else Model.Selected_Item_Indexes.Element (Model.Selected_Item_Indexes.First_Index));
         end if;
      else
         Add_Selected_Index (Model, Item_Index);
         Model.Selected_Item_Index := Item_Index;
      end if;
      Model.Info_Pane_Scroll := 0;
      Finish_Selection (Model);
   end Toggle_Visible_Selection;

   procedure Select_Visible_Range
     (Model        : in out Window_Model;
      Anchor_Index : Positive;
      Target_Index : Positive)
   is
      Count : constant Natural := Visible_Count (Model);
      First : Natural;
      Last  : Natural;

   begin
      Touch_Selection (Model);
      Reset_Type_Ahead (Model);
      if Count = 0
        or else Natural (Anchor_Index) > Count
        or else Natural (Target_Index) > Count
      then
         Clear (Model);
         return;
      end if;

      --  The range's fixed end stays its anchor, though a cursor move on the
      --  way here (Move) noted the target as the anchor.
      Note_Range_Anchor (Model, Anchor_Index);
      First := Natural'Min (Natural (Anchor_Index), Natural (Target_Index));
      Last := Natural'Max (Natural (Anchor_Index), Natural (Target_Index));

      Model.Selected_Item_Indexes.Clear;
      declare
         --  Map rows to items in one pass; a per-row scan made a long
         --  shift-click range quadratic.
         Rows : Natural_Vectors.Vector;
         Position : Natural := 0;

         procedure Note (Item : Files.Items.Directory_Item; Item_Index : Natural; Selected : Boolean) is
            pragma Unreferenced (Item, Selected);
         begin
            Position := Position + 1;
            if Position in First .. Last then
               --  Rows are distinct and the list was cleared, so append directly
               --  rather than pay Add_Selected_Index's duplicate scan.
               Rows.Append (Item_Index);
            end if;
         end Note;
      begin
         For_Each_Visible_Row (Model, Note'Access);
         Model.Selected_Item_Indexes := Rows;
      end;

      Model.Selected_Item_Index := Selection_Index_Of_Visible (Model, Target_Index);
      Model.Info_Pane_Scroll := 0;
      Finish_Selection (Model);
   end Select_Visible_Range;

   function Matching_Count (Model : Window_Model; Pattern : String) return Natural is
      Count : Natural := 0;
   begin
      for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
         if Item_Visible_At (Model, Index)
           and then Files.Prompts.Matches (To_String (Model.Items (Index).Name), Pattern)
         then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Matching_Count;

   function Next_Picture (Model : Window_Model; From_Selected : Boolean := False) return Natural is
      Count : constant Natural := Visible_Count (Model);
      Start : constant Natural :=
        (if Selected_Count (Model) = 0 then 0
         else Visible_Index_Of (Model, To_String (Selected_Item (Model).Full_Path)));

      function Is_Picture (Index : Positive) return Boolean is
         Item : constant Files.Items.Directory_Item := Visible_Item (Model, Index);
      begin
         return Files.Types."=" (Item.Kind, Files.Types.Regular_File_Item)
           and then Ada.Strings.Fixed.Index (To_String (Item.Filetype), "image/") = 1;
      end Is_Picture;
   begin
      if From_Selected and then Start > 0 and then Is_Picture (Start) then
         return Start;
      end if;
      for Step in 1 .. Count loop
         if Is_Picture ((Start + Step - 1) mod Count + 1) then
            return (Start + Step - 1) mod Count + 1;
         end if;
      end loop;
      return 0;
   end Next_Picture;

   --  Whether the item at a visible index is a song.
   function Is_Sound (Model : Window_Model; Index : Positive) return Boolean is
      Item : constant Files.Items.Directory_Item := Visible_Item (Model, Index);
   begin
      return
        Files.Types."=" (Item.Kind, Files.Types.Regular_File_Item)
        and then Ada.Strings.Fixed.Index (To_String (Item.Filetype), "audio/") = 1;
   end Is_Sound;

   function Next_Sound (Model : Window_Model; Around : Boolean := False) return Natural is
      Start : constant Natural :=
        (if Selected_Count (Model) = 0 then 0
         else Visible_Index_Of (Model, To_String (Selected_Item (Model).Full_Path)));
   begin
      if Start > 0 then
         for Index in Start + 1 .. Visible_Count (Model) loop
            if Is_Sound (Model, Index) then
               return Index;
            end if;
         end loop;
         if Around then
            for Index in 1 .. Start loop
               if Is_Sound (Model, Index) then
                  return Index;
               end if;
            end loop;
         end if;
      end if;
      return 0;
   end Next_Sound;

   function Shuffled_Sound
     (Model : Window_Model; Heard : Files.Types.String_Sets.Set; Pick : Natural) return Natural
   is
      Left : Natural_Vectors.Vector;
   begin
      for Index in 1 .. Visible_Count (Model) loop
         if Is_Sound (Model, Index)
           and then not Heard.Contains (To_String (Visible_Item (Model, Index).Full_Path))
         then
            Left.Append (Index);
         end if;
      end loop;
      return (if Left.Is_Empty then 0 else Left (Left.First_Index + Pick mod Natural (Left.Length)));
   end Shuffled_Sound;

   procedure Select_Matching (Model : in out Window_Model; Pattern : String) is
   begin
      Touch_Selection (Model);
      Reset_Type_Ahead (Model);
      Model.Selected_Item_Indexes.Clear;
      Model.Selected_Item_Index := 0;
      for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
         if Item_Visible_At (Model, Index)
           and then Files.Prompts.Matches (To_String (Model.Items (Index).Name), Pattern)
         then
            Model.Selected_Item_Indexes.Append (Natural (Index));
            if Model.Selected_Item_Index = 0 then
               Model.Selected_Item_Index := Natural (Index);
            end if;
         end if;
      end loop;
      Model.Info_Pane_Scroll := 0;
      Finish_Selection (Model);
   end Select_Matching;

   procedure Select_All_Visible
     (Model : in out Window_Model) is
   begin
      Touch_Selection (Model);
      Reset_Type_Ahead (Model);
      Model.Selected_Item_Indexes.Clear;
      Model.Selected_Item_Index := 0;

      if Model.Items.Is_Empty then
         Finish_Selection (Model);
         return;
      end if;

      for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
         if Item_Visible_At (Model, Index) then
            --  The list was cleared and indexes ascend, so each is new.
            Model.Selected_Item_Indexes.Append (Natural (Index));
            if Model.Selected_Item_Index = 0 then
               Model.Selected_Item_Index := Natural (Index);
            end if;
         end if;
      end loop;

      Model.Info_Pane_Scroll := 0;
      Finish_Selection (Model);
   end Select_All_Visible;

   procedure Clear
     (Model : in out Window_Model) is
   begin
      Touch_Selection (Model);
      Reset_Type_Ahead (Model);
      Model.Selected_Item_Index := 0;
      Model.Selected_Item_Indexes.Clear;
      Model.Range_Anchor_Path := Null_Unbounded_String;
      Model.Range_Anchor_Item := 0;
      Model.Info_Pane_Scroll := 0;
      Finish_Selection (Model);
   end Clear;

   procedure Invert
     (Model : in out Window_Model)
   is
      Primary : Natural := 0;
   begin
      Touch_Selection (Model);
      Reset_Type_Ahead (Model);

      if Model.Items.Is_Empty then
         Finish_Selection (Model);
         return;
      end if;

      declare
         --  Rebuild in one pass: visible items flip, hidden ones keep their
         --  state, and the pending create row's marker survives.
         Was_Selected : constant Selection_Flags := Selected_Flags (Model);
         Temporary    : constant Boolean :=
           Model.Selected_Item_Indexes.Contains (Temporary_Item_Index);
      begin
         Model.Selected_Item_Indexes.Clear;
         for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
            if Item_Visible_At (Model, Index) /= Was_Selected (Index) then
               Model.Selected_Item_Indexes.Append (Natural (Index));
            end if;
         end loop;
         if Temporary then
            Model.Selected_Item_Indexes.Append (Temporary_Item_Index);
         end if;
      end;

      --  Items are stored in visible order, so the lowest selected index is
      --  the first visible selected item and makes a deterministic primary.
      for Selected of Model.Selected_Item_Indexes loop
         if Primary = 0 or else Selected < Primary then
            Primary := Selected;
         end if;
      end loop;

      Model.Selected_Item_Index := Primary;
      Model.Info_Pane_Scroll := 0;
      Finish_Selection (Model);
   end Invert;

   procedure Deselect_All
     (Model : in out Window_Model) is
   begin
      --  Clear notes the selection change; no row changes otherwise.
      Clear (Model);
   end Deselect_All;

   function Cursor_Row (Model : Window_Model) return Natural is
      Item : constant Natural := Model.Cursor_Item;
   begin
      if Item in 1 .. Natural (Model.Items.Length) and then Model.Items (Item).Full_Path = Model.Cursor_Path then
         Support.Ensure_Visible_Map (Model);
         return Model.Item_Visible_Rows (Item);
      end if;
      return 0;
   end Cursor_Row;

   function Cursor_Is_Detached (Model : Window_Model) return Boolean is (Cursor_Row (Model) > 0);

   function Keyboard_Cursor (Model : Window_Model) return Natural is
      Row : constant Natural := Cursor_Row (Model);
   begin
      return (if Row > 0 then Row else Selected_Index (Model));
   end Keyboard_Cursor;

   --  Put the keyboard cursor on a visible row, apart from the selection.
   procedure Set_Cursor (Model : in out Window_Model; Visible_Index : Positive) is
      Item : constant Natural :=
        (if Natural (Visible_Index) <= Visible_Count (Model) then Selection_Index_Of_Visible (Model, Visible_Index)
         else 0);
   begin
      if Item = 0 or else Item = Temporary_Item_Index then
         return;
      end if;
      Support.Touch_Header (Model);
      Model.Cursor_Item := Item;
      Model.Cursor_Path := Visible_Item (Model, Visible_Index).Full_Path;
      Model.Reveal_Pending := True;
   end Set_Cursor;

   procedure Move_Cursor
     (Model     : in out Window_Model;
      Move      : Cursor_Move;
      Direction : Guikit.Input.Navigation_Direction := Guikit.Input.Move_Right;
      Page_Rows : Positive := 1)
   is
      Count   : constant Natural := Visible_Count (Model);
      Current : constant Natural := Keyboard_Cursor (Model);
      Stride  : constant Natural :=
        Natural'Max (1, Natural'Min (Natural (Model.Selection_Columns), Natural'Max (1, Count)));
      Page    : constant Natural := Natural (Page_Rows) * Stride;
      Next    : Natural := Current;
   begin
      if Count = 0 then
         return;
      elsif Current = 0 then
         Set_Cursor (Model, 1);
         return;
      end if;
      case Move is
         when Cursor_First     => Next := 1;
         when Cursor_Last      => Next := Count;
         when Cursor_Page_Up   => Next := (if Current <= Page then 1 else Current - Page);
         when Cursor_Page_Down => Next := (if Current + Page >= Count then Count else Current + Page);
         when Cursor_Step      =>
            case Direction is
               when Guikit.Input.Move_Left  => Next := (if Current > 1 then Current - 1 else Current);
               when Guikit.Input.Move_Right => Next := (if Current < Count then Current + 1 else Current);
               when Guikit.Input.Move_Up    => Next := (if Current > Stride then Current - Stride else Current);
               when Guikit.Input.Move_Down  =>
                  Next := (if Current + Stride <= Count then Current + Stride else Current);
            end case;
      end case;
      if Next /= Current or else not Cursor_Is_Detached (Model) then
         Set_Cursor (Model, Positive (Next));
      end if;
   end Move_Cursor;

   procedure Toggle_At_Cursor (Model : in out Window_Model) is
      Current : constant Natural := Keyboard_Cursor (Model);
   begin
      if Current > 0 then
         Toggle_Visible_Selection (Model, Positive (Current));
         Set_Cursor (Model, Positive (Current));
      end if;
   end Toggle_At_Cursor;

   procedure Move
     (Model     : in out Window_Model;
      Direction : Guikit.Input.Navigation_Direction)
   is
      Count   : constant Natural := Visible_Count (Model);
      Current : constant Natural := Keyboard_Cursor (Model);
      Stride  : constant Natural :=
        Natural'Max (1, Natural'Min (Natural (Model.Selection_Columns), Natural'Max (1, Count)));
      Next    : Natural;

      function Last_In_Column
        (Column : Positive)
         return Natural
      is
         Candidate : Natural := Natural (Column);
      begin
         while Candidate + Stride <= Count loop
            Candidate := Candidate + Stride;
         end loop;

         return Candidate;
      end Last_In_Column;
   begin
      Touch_Selection (Model);
      if Count = 0 then
         Clear (Model);
         return;
      elsif Current = 0 then
         Select_Visible (Model, 1);
         return;
      end if;

      case Direction is
         when Guikit.Input.Move_Left =>
            if Current = 1 then
               Next := Count;
            else
               Next := Current - 1;
            end if;
         when Guikit.Input.Move_Right =>
            if Current = Count then
               Next := 1;
            else
               Next := Current + 1;
            end if;
         when Guikit.Input.Move_Up =>
            if Current = 1 then
               Next := Count;
            elsif Current > Stride then
               Next := Current - Stride;
            else
               Next := Last_In_Column (Positive (Current));
            end if;
         when Guikit.Input.Move_Down =>
            if Current = Count then
               Next := 1;
            elsif Current + Stride <= Count then
               Next := Current + Stride;
            else
               Next := ((Current - 1) mod Stride) + 1;
            end if;
      end case;

      Select_Visible (Model, Positive (Next));
   end Move;

   procedure Select_First_Visible
     (Model : in out Window_Model)
   is
      Count : constant Natural := Visible_Count (Model);
   begin
      Touch_Selection (Model);
      if Count = 0 then
         Clear (Model);
      else
         Select_Visible (Model, 1);
      end if;
   end Select_First_Visible;

   procedure Select_Last_Visible
     (Model : in out Window_Model)
   is
      Count : constant Natural := Visible_Count (Model);
   begin
      Touch_Selection (Model);
      if Count = 0 then
         Clear (Model);
      else
         Select_Visible (Model, Positive (Count));
      end if;
   end Select_Last_Visible;

   procedure Move_By_Page
     (Model     : in out Window_Model;
      Page_Rows : Positive;
      Down      : Boolean)
   is
      Count   : constant Natural := Visible_Count (Model);
      Current : constant Natural := Keyboard_Cursor (Model);
      Stride  : constant Natural :=
        Natural'Max (1, Natural'Min (Natural (Model.Selection_Columns), Natural'Max (1, Count)));
      Step    : constant Natural := Natural (Page_Rows) * Stride;
      Next    : Natural;
   begin
      Touch_Selection (Model);
      if Count = 0 then
         Clear (Model);
         return;
      elsif Current = 0 then
         Select_Visible (Model, 1);
         return;
      end if;

      if Down then
         if Current + Step >= Count then
            Next := Count;
         else
            Next := Current + Step;
         end if;
      else
         if Current <= Step then
            Next := 1;
         else
            Next := Current - Step;
         end if;
      end if;

      Select_Visible (Model, Positive (Next));
   end Move_By_Page;

   procedure Set_Grid_Columns
     (Model   : in out Window_Model;
      Columns : Positive) is
   begin
      --  Called before every key dispatch; an unconditional bump invalidated
      --  the render cache and forced a full snapshot rebuild per keystroke.
      if Model.Selection_Columns = Columns then
         return;
      end if;
      Touch_Header (Model);
      Model.Selection_Columns := Columns;
   end Set_Grid_Columns;

   function Is_Selected
     (Model         : Window_Model;
      Visible_Index : Positive)
      return Boolean is
   begin
      return Selection_Contains (Model, Selection_Index_Of_Visible (Model, Visible_Index));
   end Is_Selected;

   function Selected_Index
     (Model : Window_Model)
      return Natural
     renames Files.Model.Support.Selected_Index;

   function Selected_Count
     (Model : Window_Model)
      return Natural
     renames Files.Model.Support.Selected_Count;

   function Selected_Name
     (Model : Window_Model)
      return String is
     (To_String (Selected_Item (Model).Name));

   function Selected_Item
     (Model : Window_Model)
      return Files.Items.Directory_Item
     renames Files.Model.Support.Selected_Item;

   function Selected_Items
     (Model : Window_Model;
      Limit : Natural := Natural'Last)
      return Files.Items.Item_Vectors.Vector
     renames Files.Model.Support.Selected_Items;

   function Outermost_Items (Model : Window_Model) return Files.Items.Item_Vectors.Vector
     renames Files.Model.Support.Outermost_Items;

   function Outermost_Paths (Model : Window_Model) return Files.Types.String_Vectors.Vector is
   begin
      return Result : Files.Types.String_Vectors.Vector do
         for Item of Outermost_Items (Model) loop
            Result.Append (Item.Full_Path);
         end loop;
      end return;
   end Outermost_Paths;

   procedure For_Each_Selected_Item
     (Model : Window_Model;
      Visit : not null access procedure (Item : Files.Items.Directory_Item)) is
   begin
      Files.Model.Support.For_Each_Selected_Item (Model, Visit);
   end For_Each_Selected_Item;

   function Two_Files_Selected (Model : Window_Model) return Boolean is
      use type Files.Types.Item_Kind;
   begin
      if Selected_Count (Model) /= 2 then
         return False;
      end if;
      declare
         Items : constant Files.Items.Item_Vectors.Vector := Selected_Items (Model, Limit => 3);
      begin
         return Natural (Items.Length) = 2
           and then (for all Item of Items =>
                       Item.Kind = Files.Types.Regular_File_Item or else Item.Kind = Files.Types.Executable_Item);
      end;
   end Two_Files_Selected;

   function Two_Folders_Selected (Model : Window_Model) return Boolean is
     (Selected_Count (Model) = 2 and then not Includes_Temporary (Model)
      and then Natural (Outermost_Items (Model).Length) = 2
      and then (for all Item of Outermost_Items (Model) =>
                  Files.Types."=" (Item.Kind, Files.Types.Directory_Item)));

   function One_PDF_Selected (Model : Window_Model) return Boolean is
     (One_File_Selected (Model) and then To_String (Selected_Item (Model).Filetype) = "application/pdf");

   function Several_PDFs_Selected (Model : Window_Model) return Boolean is
     (Selected_Count (Model) > 1 and then not Includes_Temporary (Model)
      and then (for all Index of Model.Selected_Item_Indexes =>
                  Index in Model.Items.First_Index .. Model.Items.Last_Index
                  and then Model.Items (Index).Kind in Files.Types.File_Content_Kind
                  and then To_String (Model.Items (Index).Filetype) = "application/pdf"));

   function Permissions_Can_Change (Model : Window_Model) return Boolean is
     ((not Model.Host_Sample.Sampled or else Model.Host_Sample.Permissions_Supported)
      and then (for some Index of Model.Selected_Item_Indexes =>
                  Index in Model.Items.First_Index .. Model.Items.Last_Index
                  and then Model.Items (Index).Mode_Available));

   function One_Sound_Selected (Model : Window_Model) return Boolean is
     (One_File_Selected (Model)
      and then Files.File_Types.Is_Sound (To_String (Selected_Item (Model).Filetype)));

   function Includes_File (Model : Window_Model) return Boolean is
     (for some Index of Model.Selected_Item_Indexes =>
         --  An index past the loaded items is the transient create-file row.
         Index in Model.Items.First_Index .. Model.Items.Last_Index
         and then Model.Items (Index).Kind in Files.Types.File_Content_Kind | Files.Types.Symlink_Item);

   function Includes_Turnable_Picture (Model : Window_Model) return Boolean is
     (for some Index of Model.Selected_Item_Indexes =>
         --  An index past the loaded items is the transient create-file row.
         Index in Model.Items.First_Index .. Model.Items.Last_Index
         and then Files.File_Types.Is_Turnable_Picture (To_String (Model.Items (Index).Filetype)));

   function Includes_Picture (Model : Window_Model) return Boolean is
     (for some Index of Model.Selected_Item_Indexes =>
         Index in Model.Items.First_Index .. Model.Items.Last_Index
         and then Files.File_Types.Is_Picture (To_String (Model.Items (Index).Filetype)));

   function One_File_Selected (Model : Window_Model) return Boolean is
      use type Files.Types.Item_Kind;
   begin
      if Selected_Count (Model) /= 1 then
         return False;
      end if;
      declare
         Items : constant Files.Items.Item_Vectors.Vector := Selected_Items (Model, Limit => 2);
      begin
         return Natural (Items.Length) = 1
           and then Items.First_Element.Kind in Files.Types.Regular_File_Item | Files.Types.Executable_Item;
      end;
   end One_File_Selected;

   function One_Folder_Selected (Model : Window_Model) return Boolean is
      use type Files.Types.Item_Kind;
   begin
      if Selected_Count (Model) /= 1 then
         return False;
      end if;
      declare
         Items : constant Files.Items.Item_Vectors.Vector := Selected_Items (Model, Limit => 2);
      begin
         return Natural (Items.Length) = 1 and then Items.First_Element.Kind = Files.Types.Directory_Item;
      end;
   end One_Folder_Selected;

   function Has_Archive (Model : Window_Model) return Boolean is
      --  A cache of what the model holds, filled through a constant view as
      --  the visible-row map is (Support.Ensure_Visible_Map).
      type Model_Access is access all Window_Model;
      Cache : constant Model_Access := Model'Unrestricted_Access;

      --  Read in place, and only up to the first archive.
      function Any_Archive return Boolean is
      begin
         --  An index past the loaded items is the transient create-file row.
         for Index of Model.Selected_Item_Indexes loop
            if Index in Model.Items.First_Index .. Model.Items.Last_Index
              and then Files.File_Types.Is_Extractable_Archive (To_String (Model.Items (Index).Name))
            then
               return True;
            end if;
         end loop;
         return False;
      end Any_Archive;
   begin
      if Model.Archive_Memo_Selection /= Model.Selection_Revision_Value
        or else Model.Archive_Memo_Rows /= Model.Rows_Revision_Value
      then
         Cache.Archive_Memo_Value := Any_Archive;
         Cache.Archive_Memo_Selection := Model.Selection_Revision_Value;
         Cache.Archive_Memo_Rows := Model.Rows_Revision_Value;
      end if;
      return Model.Archive_Memo_Value;
   end Has_Archive;

   function Selected_Paths
     (Model : Window_Model)
      return Files.Types.String_Vectors.Vector
     renames Files.Model.Support.Selected_Paths;

   procedure Restore
     (Model        : in out Window_Model;
      Paths        : Files.Types.String_Vectors.Vector;
      Primary_Path : String)
     renames Files.Model.Support.Restore_Selection;

   function Includes_Temporary
     (Model : Window_Model)
      return Boolean
     renames Files.Model.Support.Selection_Includes_Temporary;

   function Metadata_Refusal_Of
     (Model         : Window_Model;
      What          : Editable_Metadata;
      Host_Supports : Boolean)
      return Metadata_Refusal
   is
   begin
      if Selected_Count (Model) = 0 then
         return Metadata_None_Selected;
      elsif Selected_Count (Model) > 1 then
         return Metadata_Several_Selected;
      elsif Includes_Temporary (Model) then
         return Metadata_Create_Pending;
      elsif Current_Is_Trash (Model) then
         return Metadata_In_Trash;
      elsif not Host_Supports then
         return Metadata_Host_Unsupported;
      end if;
      declare
         Item : constant Files.Items.Directory_Item := Selected_Item (Model);
      begin
         return
           (if (case What is
                   when Ownership_Metadata   => Item.Ownership_Available,
                   when Permissions_Metadata => Item.Mode_Available)
            then Metadata_Not_Refused
            else Metadata_Unread);
      end;
   end Metadata_Refusal_Of;

   function Metadata_Editable
     (Model         : Window_Model;
      What          : Editable_Metadata;
      Host_Supports : Boolean)
      return Boolean is
     (Metadata_Refusal_Of (Model, What, Host_Supports) = Metadata_Not_Refused);

   --  Select the first visible item Matches accepts, as Select_By_Name and
   --  Select_By_Path do: anchor, rename and reveal follow it.
   function Select_First_Matching
     (Model   : in out Window_Model;
      Matches : not null access function (Item : Files.Items.Directory_Item) return Boolean)
      return Boolean is
   begin
      Touch_Selection (Model);
      Model.Selected_Item_Index := 0;
      Model.Selected_Item_Indexes.Clear;
      Model.Range_Anchor_Path := Null_Unbounded_String;
      Model.Range_Anchor_Item := 0;
      Reset_Quick_Look (Model);
      if not Model.Items.Is_Empty then
         for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
            --  Read in place: copying every item to compare its name cost more
            --  than the search after a reload of a large folder.
            if Matches (Model.Items (Index))
              and then Item_Visible_At (Model, Index)
            then
               Model.Selected_Item_Index := Natural (Index);
               Add_Selected_Index (Model, Model.Selected_Item_Index);
               Model.Range_Anchor_Path := Model.Items (Index).Full_Path;
               Model.Range_Anchor_Item := Natural (Index);
               Finish_Selection (Model);
               Model.Reveal_Pending := True;
               return True;
            end if;
         end loop;
      end if;

      Finish_Selection (Model);
      return False;
   end Select_First_Matching;

   function Select_By_Name
     (Model : in out Window_Model;
      Name  : String)
      return Boolean
   is
      function Named (Item : Files.Items.Directory_Item) return Boolean is (Item.Name = Name);
   begin
      return Select_First_Matching (Model, Named'Access);
   end Select_By_Name;

   function Select_By_Path
     (Model : in out Window_Model;
      Path  : String)
      return Boolean
   is
      function At_Path (Item : Files.Items.Directory_Item) return Boolean is (Item.Full_Path = Path);
   begin
      return Select_First_Matching (Model, At_Path'Access);
   end Select_By_Path;

   procedure Set_Page_Rows (Model : in out Window_Model; Rows : Positive) is
   begin
      Model.Selection_Page_Rows_Value := Rows;
   end Set_Page_Rows;

   function Page_Rows (Model : Window_Model) return Positive is
     (Model.Selection_Page_Rows_Value);

   procedure Select_Visible_Set
     (Model   : in out Window_Model;
      Indexes : Visible_Index_List)
   is
      function Hash (Item : Natural) return Ada.Containers.Hash_Type is (Ada.Containers.Hash_Type (Item));
      package Item_Sets is new Ada.Containers.Hashed_Sets
        (Element_Type => Natural, Hash => Hash, Equivalent_Elements => "=");
      --  The items already chosen: as many as the list names, not one flag
      --  per loaded item, as a marquee drag selects on every move.
      Taken       : Item_Sets.Set;
      Chosen      : Natural_Vectors.Vector;
      Primary     : Natural := 0;
      Map_Count   : Natural;
      Temporary_Row : Natural := 0;
   begin
      --  Read through the cached visible-row map in place: a marquee drag
      --  selects on every move, and testing each item against the filter
      --  again (or copying the map) was most of it.
      Support.Ensure_Visible_Map (Model);
      Map_Count := Natural (Model.Visible_Items.Length);
      if Temporary_Is_Visible (Model) then
         Temporary_Row := Map_Count + 1;
      end if;
      for Visible of Indexes loop
         if Visible <= Map_Count or else Visible = Temporary_Row then
            declare
               Item : constant Natural :=
                 (if Visible <= Map_Count then Model.Visible_Items (Visible) else Temporary_Item_Index);
            begin
               if not Taken.Contains (Item) then
                  Taken.Insert (Item);
                  Chosen.Append (Item);
               end if;
               Primary := Item;
            end;
         end if;
      end loop;
      --  A rubber band that has not moved asks for the selection it already
      --  has; changing nothing then leaves the snapshot to be reused.
      if Natural_Vectors."=" (Chosen, Model.Selected_Item_Indexes) and then Primary = Model.Selected_Item_Index then
         return;
      end if;
      Clear (Model);
      Model.Selected_Item_Indexes := Chosen;
      Model.Selected_Item_Index := Primary;
      Finish_Selection (Model);
   end Select_Visible_Set;

   function Visible_Rows_Key
     (Model : Window_Model)
      return Natural
   is
   begin
      Support.Ensure_Visible_Map (Model);
      return (Model.Visible_Generation mod (Natural'Last / 2)) * 2 + (if Temporary_Is_Visible (Model) then 1 else 0);
   end Visible_Rows_Key;

   function Range_Anchor
     (Model : Window_Model)
      return Natural
   is
      --  The anchor's row: from its noted item when that is still the
      --  anchor's path (the common case, no search), else by its path.
      function Anchor_Row return Natural is
         Item : constant Natural := Model.Range_Anchor_Item;
      begin
         if Length (Model.Range_Anchor_Path) = 0 then
            return 0;
         end if;
         if Item in 1 .. Natural (Model.Items.Length)
           and then Model.Items (Item).Full_Path = Model.Range_Anchor_Path
         then
            Support.Ensure_Visible_Map (Model);
            return Model.Item_Visible_Rows (Item);
         end if;
         return Visible_Index_Of (Model, To_String (Model.Range_Anchor_Path));
      end Anchor_Row;

      Anchor : constant Natural := Anchor_Row;
   begin
      if Anchor > 0 and then Selected_Count (Model) > 0 then
         return Anchor;
      end if;
      return Selected_Index (Model);
   end Range_Anchor;

   function Move_Would_Wrap
     (Model     : Window_Model;
      Direction : Guikit.Input.Navigation_Direction)
      return Boolean
   is
      Count   : constant Natural := Visible_Count (Model);
      Current : constant Natural := Selected_Index (Model);
      --  As Move steps a row.
      Stride  : constant Natural :=
        Natural'Max (1, Natural'Min (Natural (Model.Selection_Columns), Natural'Max (1, Count)));
   begin
      if Count = 0 or else Current = 0 then
         return False;
      end if;
      case Direction is
         when Guikit.Input.Move_Left  => return Current = 1;
         when Guikit.Input.Move_Right => return Current = Count;
         when Guikit.Input.Move_Up    => return Current <= Stride;
         when Guikit.Input.Move_Down  => return Current + Stride > Count;
      end case;
   end Move_Would_Wrap;

end Files.Model.Selection;

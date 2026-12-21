with Files.UI_Types;
with Guikit.Bidi;
with Guikit.Utf8.Editing;
with Files.Model.Support;
with Files.Name_Parts;

package body Files.Model.Rename is

   use Files.Model.Support;
   use Ada.Strings.Unbounded;
   use type Files.UI_Types.Focus_Target;
   use type Guikit.Input.Navigation_Direction;
   use type Files.Preference_Types.Group_Mode;

   --  The group band the pending create row falls in under the model's
   --  grouping (its name decides its label), or 0 when nothing is grouped
   --  or no create row is pending.
   function Temporary_Band (Model : Window_Model) return Natural is
   begin
      if not Model.Temporary.Active or else Model.Grouping.Mode = Files.Preference_Types.No_Grouping then
         return 0;
      end if;
      return Group_Band (Model, Temporary_Item (Model));
   end Temporary_Band;

   --  The 1-based index into the rename fields for the field shown at
   --  Visible_Index, or zero when that row has no active rename field.
   function Find_Rename_Field
     (Model         : Window_Model;
      Visible_Index : Positive)
      return Natural
   is
      Row : constant Natural := Selection_Index_Of_Visible (Model, Visible_Index);
   begin
      if Row = 0 then
         return 0;
      end if;

      for Index in Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
         if Model.Rename.Fields.Element (Index).Item_Index = Row then
            return Index;
         end if;
      end loop;

      return 0;
   end Find_Rename_Field;

   --  Return the first rename field's text, or an empty string when inactive.
   --
   --  @param Model Model to inspect.
   --  @return The active rename text, or "" when no rename is active.
   function First_Rename_Value
     (Model : Window_Model)
      return String is
   begin
      if Model.Rename.Fields.Is_Empty then
         return "";
      else
         return To_String (Model.Rename.Fields.First_Element.Edit.Text);
      end if;
   end First_Rename_Value;

   --  Insert Text into Old at the byte offset Cursor (clamped into range).
   function Insert_Text_At
     (Old    : String;
      Cursor : Natural;
      Text   : String)
      return String renames Guikit.Utf8.Editing.Insert_At;

   --  Whether Field has text selected.
   function Has_Selection (Field : Rename_Field) return Boolean is
     (Field.Selecting and then Natural'Min (Field.Anchor, Length (Field.Edit.Text)) /= Field.Edit.Cursor);

   --  Take Field's selected text out, leaving the caret where it was and
   --  nothing selected. Nothing changes when nothing is selected.
   procedure Remove_Selection (Field : in out Rename_Field) is
      Old   : constant String := To_String (Field.Edit.Text);
      Other : constant Natural := Natural'Min (Field.Anchor, Old'Length);
      Caret : constant Natural := Natural'Min (Field.Edit.Cursor, Old'Length);
      From  : constant Natural := Natural'Min (Other, Caret);
      To    : constant Natural := Natural'Max (Other, Caret);
   begin
      if Has_Selection (Field) then
         Field.Edit.Text :=
           To_Unbounded_String (Old (Old'First .. Old'First + From - 1) & Old (Old'First + To .. Old'Last));
         Field.Edit.Cursor := From;
      end if;
      Field.Selecting := False;
   end Remove_Selection;

   --  Before Field's caret moves: a move that selects begins the selection
   --  at the caret, or keeps where it began; any other ends it.
   procedure Keep_Or_End_Selection (Field : in out Rename_Field; Extend : Boolean) is
   begin
      if Extend and then not Field.Selecting then
         Field.Anchor := Field.Edit.Cursor;
      end if;
      Field.Selecting := Extend;
   end Keep_Or_End_Selection;

   --  Return the byte offset before a name's extension: the position of the
   --  last non-leading dot, or the name length when there is no extension.
   --
   --  @param Name File name.
   --  @return Byte offset before the extension (name-relative).
   function Caret_Before_Extension
     (Name : String)
      return Natural
   is
      Start : constant Natural := Files.Name_Parts.Extension_Start (Name);
      Dot   : constant Natural := (if Start = 0 then 0 else Start - Name'First);
   begin
      if Dot = 0 then
         return Name'Length;
      else
         return Guikit.Utf8.Editing.Boundary_At_Or_Before (Name, Dot);
      end if;
   end Caret_Before_Extension;

   --  Return the loaded-item indexes of the current real (non-temporary)
   --  selection, in loaded order, for populating rename fields.
   --
   --  @param Model Model to inspect.
   --  @return Loaded-item indexes of the real selection.
   function Selected_Loaded_Indexes
     (Model : Window_Model)
      return Natural_Vectors.Vector
   is
      Result : Natural_Vectors.Vector;
   begin
      if Model.Items.Is_Empty then
         return Result;
      end if;

      declare
         Selected : constant Selection_Flags := Selected_Flags (Model);
      begin
         for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
            if Selected (Index)
              and then Item_Visible_At (Model, Index)
            then
               Result.Append (Natural (Index));
            end if;
         end loop;
      end;

      return Result;
   end Selected_Loaded_Indexes;

   --  Update the temporary-item name buffer to track its rename field's value.
   --
   --  @param Model Model to update.
   --  @param Field The temporary item's rename field.
   procedure Sync_Temporary_From_Field
     (Model : in out Window_Model;
      Field : Rename_Field) is
      Creating : constant Boolean := Field.Item_Index = Temporary_Item_Index and then Model.Temporary.Active;
      Before   : constant Natural := (if Creating then Temporary_Band (Model) else 0);
   begin
      if Creating then
         Support.Touch_Listing (Model);
         Model.Temporary.Name := Field.Edit.Text;
      end if;
      --  The pending create row's name decides its group band (its label)
      --  in a grouped view: a rename patch keeps the band headers as built,
      --  so a name that moves it to another band rebuilds the rows.
      if Creating and then Temporary_Band (Model) /= Before then
         Touch (Model);
      else
         Touch_Rename (Model);
      end if;
      --  The pending item is selected while it is named, so an open info
      --  pane describes it by that name (its type, its extension's line).
      if Creating then
         Touch_Info (Model);
      end if;
   end Sync_Temporary_From_Field;

   function Is_Enabled
     (Model : Window_Model)
      return Boolean is
     (Selected_Count (Model) >= 1 and then not Selection_Includes_Temporary (Model));

   procedure Toggle
     (Model : in out Window_Model) is
   begin
      Touch (Model);
      Support.Touch_Listing (Model);
      if Model.Rename.Active then
         if Is_Temporary_Rename (Model) then
            --  Which also takes the focus from the rename field.
            Cancel_Create_File (Model);
            return;
         end if;

         Reset_Rename_State (Model);
      elsif Is_Enabled (Model) then
         Clear_Overlay_State_For_Edit (Model);
         Model.Rename.Fields.Clear;
         declare
            Indexes : constant Natural_Vectors.Vector := Selected_Loaded_Indexes (Model);
         begin
            for Item_Index of Indexes loop
               declare
                  Name : constant String :=
                    To_String (Model.Items.Element (Item_Index).Name);
               begin
                  Model.Rename.Fields.Append
                    (Rename_Field'
                       (Item_Index => Item_Index,
                        Edit       => (Text => To_Unbounded_String (Name), Cursor => Caret_Before_Extension (Name)),
                        others     => <>));
               end;
            end loop;
         end;

         if not Model.Rename.Fields.Is_Empty then
            Model.Rename.Active := True;
            Model.Focus_Value := Files.UI_Types.Focus_Rename_Input;
         end if;
      end if;
   end Toggle;

   function Is_Active
     (Model : Window_Model)
      return Boolean is
     (Model.Rename.Active);

   function Text
     (Model : Window_Model)
      return String is
     (First_Rename_Value (Model));

   procedure Set_Text
     (Model : in out Window_Model;
      Text  : String) is
   begin
      Touch_Rename (Model);
      Support.Touch_Listing (Model);
      if Model.Rename.Active and then not Model.Rename.Fields.Is_Empty then
         declare
            Field : Rename_Field := Model.Rename.Fields.First_Element;
         begin
            Field.Edit.Text := To_Unbounded_String (Text);
            Field.Edit.Cursor := Text'Length;
            Model.Rename.Fields.Replace_Element (Model.Rename.Fields.First_Index, Field);
            Sync_Temporary_From_Field (Model, Field);
         end;
      end if;
   end Set_Text;

   function Selected_Names (Model : Window_Model) return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector;
   begin
      for Index of Selected_Loaded_Indexes (Model) loop
         Result.Append (Model.Items (Index).Name);
      end loop;
      return Result;
   end Selected_Names;

   function Folder_Names (Model : Window_Model) return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector;
   begin
      for Item of Model.Items loop
         Result.Append (Item.Name);
      end loop;
      return Result;
   end Folder_Names;

   procedure Set_Texts
     (Model : in out Window_Model;
      Names : Files.Types.String_Vectors.Vector)
   is
      Next : Positive := 1;
   begin
      Touch_Rename (Model);
      Support.Touch_Listing (Model);
      for Place in Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
         declare
            Field : Rename_Field := Model.Rename.Fields (Place);
         begin
            --  The targets: the fields over real items, in order (Targets).
            if Field.Item_Index in 1 .. Natural (Model.Items.Last_Index) then
               if Next <= Natural (Names.Length) then
                  Field.Edit.Text := Names (Next);
                  Field.Edit.Cursor := Length (Names (Next));
                  Field.Anchor := Field.Edit.Cursor;
                  Model.Rename.Fields.Replace_Element (Place, Field);
               end if;
               Next := Next + 1;
            end if;
         end;
      end loop;
   end Set_Texts;

   function Insert_At_Carets
     (Model : in out Window_Model;
      Text  : String)
      return Boolean
   is
      Changed : Boolean := False;
   begin
      if Text = "" then
         return False;
      end if;

      for Index in Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
         declare
            Field : Rename_Field := Model.Rename.Fields.Element (Index);
         begin
            --  What is typed replaces the selected text.
            Remove_Selection (Field);
            declare
               Old  : constant String := To_String (Field.Edit.Text);
               Base : constant Natural := Natural'Min (Field.Edit.Cursor, Old'Length);
            begin
               Field.Edit.Text := To_Unbounded_String (Insert_Text_At (Old, Base, Text));
               Field.Edit.Cursor := Base + Text'Length;
            end;
            Model.Rename.Fields.Replace_Element (Index, Field);
            Sync_Temporary_From_Field (Model, Field);
            Changed := True;
         end;
      end loop;

      --  Nothing typed, or no field to type into, changes nothing to redraw.
      if Changed then
         Touch_Rename (Model);
         Support.Touch_Listing (Model);
      end if;
      return Changed;
   end Insert_At_Carets;

   function Delete
     (Model    : in out Window_Model;
      Backward : Boolean;
      By_Word  : Boolean := False)
      return Boolean
   is
      Changed : Boolean := False;
   begin
      for Index in Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
         declare
            Field      : Rename_Field := Model.Rename.Fields.Element (Index);
            Text       : constant String := To_String (Field.Edit.Text);
            New_Text   : Unbounded_String;
            New_Cursor : Natural;
         begin
            --  With text selected, either delete takes the selection out.
            if Has_Selection (Field) then
               Remove_Selection (Field);
               New_Text := Field.Edit.Text;
               New_Cursor := Field.Edit.Cursor;
            else
               Guikit.Utf8.Editing.Delete_At (Text, Field.Edit.Cursor, Backward, By_Word, New_Text, New_Cursor);
            end if;
            if Length (New_Text) /= Text'Length then
               Field.Edit.Text := New_Text;
               Field.Edit.Cursor := New_Cursor;
               Field.Selecting := False;
               Model.Rename.Fields.Replace_Element (Index, Field);
               Sync_Temporary_From_Field (Model, Field);
               Changed := True;
            end if;
         end;
      end loop;

      --  A key that deleted nothing changes nothing to redraw.
      if Changed then
         Touch_Rename (Model);
         Support.Touch_Listing (Model);
      end if;
      return Changed;
   end Delete;

   function Move_All_Carets
     (Model     : in out Window_Model;
      Direction : Guikit.Input.Navigation_Direction;
      By_Word   : Boolean := False;
      Extend : Boolean := False)
      return Boolean
   is
      Backward : constant Boolean :=
        Direction = Guikit.Input.Move_Left or else Direction = Guikit.Input.Move_Up;
      Changed  : Boolean := False;
   begin
      for Index in Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
         declare
            Field      : Rename_Field := Model.Rename.Fields.Element (Index);
            Text       : constant String := To_String (Field.Edit.Text);
            New_Cursor : Natural := Field.Edit.Cursor;
         begin
            if Direction in Guikit.Input.Move_Left | Guikit.Input.Move_Right then
               New_Cursor :=
                 Guikit.Bidi.Caret_Step
                   (Text, Field.Edit.Cursor, Rightward => Direction = Guikit.Input.Move_Right, By_Word => By_Word);
            elsif By_Word then
               New_Cursor :=
                 (if Backward then Guikit.Utf8.Editing.Previous_Word_Boundary (Text, Field.Edit.Cursor)
                  else Guikit.Utf8.Editing.Next_Word_Boundary (Text, Field.Edit.Cursor));
            elsif Backward then
               if Field.Edit.Cursor > 0 then
                  New_Cursor := Guikit.Utf8.Editing.Previous_Boundary (Text, Field.Edit.Cursor);
               end if;
            elsif Field.Edit.Cursor < Text'Length then
               New_Cursor := Guikit.Utf8.Editing.Next_Boundary (Text, Field.Edit.Cursor);
            end if;

            --  A caret that moves leaves nothing selected, unless it is
            --  moved to select.
            if New_Cursor /= Field.Edit.Cursor or else (Field.Selecting and then not Extend) then
               Keep_Or_End_Selection (Field, Extend);
               Field.Edit.Cursor := New_Cursor;
               Model.Rename.Fields.Replace_Element (Index, Field);
               Changed := True;
            end if;
         end;
      end loop;

      --  A key that moved no caret changes nothing to redraw.
      if Changed then
         Touch_Rename (Model);
      end if;
      return Changed;
   end Move_All_Carets;

   function Set_All_Carets_Home
     (Model : in out Window_Model;
      Extend : Boolean := False)
      return Boolean
   is
      Changed : Boolean := False;
   begin
      Touch_Rename (Model);
      for Index in Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
         declare
            Field : Rename_Field := Model.Rename.Fields.Element (Index);
         begin
            if Field.Edit.Cursor /= 0 or else (Field.Selecting and then not Extend) then
               Keep_Or_End_Selection (Field, Extend);
               Field.Edit.Cursor := 0;
               Model.Rename.Fields.Replace_Element (Index, Field);
               Changed := True;
            end if;
         end;
      end loop;

      return Changed;
   end Set_All_Carets_Home;

   function Set_All_Carets_End
     (Model : in out Window_Model;
      Extend : Boolean := False)
      return Boolean
   is
      Changed : Boolean := False;
   begin
      Touch_Rename (Model);
      for Index in Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
         declare
            Field : Rename_Field := Model.Rename.Fields.Element (Index);
            Last  : constant Natural := Length (Field.Edit.Text);
         begin
            if Field.Edit.Cursor /= Last or else (Field.Selecting and then not Extend) then
               Keep_Or_End_Selection (Field, Extend);
               Field.Edit.Cursor := Last;
               Model.Rename.Fields.Replace_Element (Index, Field);
               Changed := True;
            end if;
         end;
      end loop;

      return Changed;
   end Set_All_Carets_End;

   procedure Set_Caret
     (Model         : in out Window_Model;
      Visible_Index : Natural;
      Position      : Natural;
      Extend        : Boolean := False) is
   begin
      Touch_Rename (Model);
      if Visible_Index = 0 or else not Model.Rename.Active then
         return;
      end if;

      declare
         Field_Index : constant Natural := Find_Rename_Field (Model, Positive (Visible_Index));
      begin
         if Field_Index /= 0 then
            declare
               Field : Rename_Field := Model.Rename.Fields.Element (Field_Index);
            begin
               Keep_Or_End_Selection (Field, Extend);
               Field.Edit.Cursor := Guikit.Utf8.Editing.Boundary_At_Or_Before (To_String (Field.Edit.Text), Position);
               Model.Rename.Fields.Replace_Element (Field_Index, Field);
            end;
         end if;
      end;
   end Set_Caret;

   procedure Select_Word
     (Model         : in out Window_Model;
      Visible_Index : Natural;
      Position      : Natural)
   is
      Field_Index : constant Natural :=
        (if Visible_Index = 0 or else not Model.Rename.Active then 0
         else Find_Rename_Field (Model, Positive (Visible_Index)));
   begin
      Touch_Rename (Model);
      if Field_Index = 0 then
         return;
      end if;
      declare
         Field : Rename_Field := Model.Rename.Fields.Element (Field_Index);
         Text  : constant String := To_String (Field.Edit.Text);
         Last  : constant Natural :=
           Guikit.Utf8.Editing.Next_Word_Boundary (Text, Natural'Min (Position, Text'Length));
      begin
         Field.Anchor := Guikit.Utf8.Editing.Previous_Word_Boundary (Text, Last);
         Field.Edit.Cursor := Last;
         Field.Selecting := True;
         Model.Rename.Fields.Replace_Element (Field_Index, Field);
      end;
   end Select_Word;

   function Selected_Text
     (Model : Window_Model)
      return String is
   begin
      if Model.Rename.Active then
         for Field of Model.Rename.Fields loop
            if Has_Selection (Field) then
               declare
                  Text  : constant String := To_String (Field.Edit.Text);
                  Other : constant Natural := Natural'Min (Field.Anchor, Text'Length);
                  From  : constant Natural := Natural'Min (Other, Field.Edit.Cursor);
                  To    : constant Natural := Natural'Max (Other, Field.Edit.Cursor);
               begin
                  return Text (Text'First + From .. Text'First + To - 1);
               end;
            end if;
         end loop;
      end if;
      return "";
   end Selected_Text;

   function Select_All
     (Model : in out Window_Model)
      return Boolean is
   begin
      if not Model.Rename.Active or else Model.Rename.Fields.Is_Empty then
         return False;
      end if;
      for Field of Model.Rename.Fields loop
         Field.Anchor := 0;
         Field.Edit.Cursor := Length (Field.Edit.Text);
         Field.Selecting := True;
      end loop;
      Touch_Rename (Model);
      return True;
   end Select_All;

   function Deselect_All
     (Model : in out Window_Model)
      return Boolean is
   begin
      if not Model.Rename.Active or else Model.Rename.Fields.Is_Empty then
         return False;
      end if;
      for Field of Model.Rename.Fields loop
         Field.Selecting := False;
      end loop;
      Touch_Rename (Model);
      return True;
   end Deselect_All;

   procedure For_Each_Field
     (Model : Window_Model;
      Visit : not null access procedure
        (Item_Index : Natural; Value : UString; Cursor : Natural; Anchor : Natural)) is
   begin
      if Model.Rename.Active then
         for Field of Model.Rename.Fields loop
            Visit
              (Field.Item_Index, Field.Edit.Text, Field.Edit.Cursor,
               (if Has_Selection (Field) then Natural'Min (Field.Anchor, Length (Field.Edit.Text))
                else Field.Edit.Cursor));
         end loop;
      end if;
   end For_Each_Field;

   function Targets
     (Model : Window_Model)
      return Target_Vectors.Vector
   is
      Result : Target_Vectors.Vector;
   begin
      for Field of Model.Rename.Fields loop
         if Field.Item_Index in 1 .. Natural (Model.Items.Last_Index) then
            declare
               Item : constant Files.Items.Directory_Item :=
                 Model.Items.Element (Positive (Field.Item_Index));
            begin
               Result.Append
                 (Rename_Target'
                    (Item_Index    => Field.Item_Index,
                     Old_Full_Path => Item.Full_Path,
                     Old_Name      => Item.Name,
                     New_Name      => Field.Edit.Text));
            end;
         end if;
      end loop;

      return Result;
   end Targets;

end Files.Model.Rename;

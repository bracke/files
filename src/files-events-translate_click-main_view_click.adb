with Files.Rendering.Layouts.Details;
with Files.Preference_Types;
with Files.Types;
with Files.Rendering.Layouts;
separate (Files.Events.Translate_Click)
--  The main view: details header, items, and the empty-space marquee.
procedure Main_View_Click (Handled : out Boolean; Result : out Input_Action) is
   Row         : Natural := 0;
   --  The items' text is sized with their icons.
   Item_Line   : constant Positive :=
     Files.Rendering.Item_Line_Height (Line_Height, Snapshot.View_Mode, Snapshot.Icon_Zoom);
begin
   Handled := True;
   --  A press on a header separator begins a column resize and takes
   --  precedence over the sort click on the header cell behind it.
   declare
      Separator : constant Files.Rendering.Layouts.Details.Detail_Column_Separator :=
        Files.Rendering.Hit.Details_Header_Separator_At (Snapshot, Layout, X, Y, Line_Height);
   begin
      if Separator.Present then
         Result :=
           Column_Resize_Begin_Action
             (Separator.Column, Separator.Origin_X, Separator.Width);
         return;
      end if;
   end;

   --  A press on a header cell body either begins a column-reorder drag (for
   --  the optional columns) or, for the mandatory name column, sorts on the
   --  spot. The reorder-begin arms shell-owned drag state: the shell sorts on
   --  release when the press never crossed the drag threshold, so a reorder
   --  drag never also fires a sort click.
   declare
      Cell : constant Files.Rendering.Layouts.Details.Detail_Header_Cell :=
        Files.Rendering.Hit.Details_Header_Cell_At (Snapshot, Layout, X, Y, Line_Height);
   begin
      if Cell.Present then
         if Cell.Column in Files.Preference_Types.Optional_Detail_Column then
            Result := Column_Reorder_Begin_Action (Cell.Column, X, Cell.Command);
            return;
         elsif Cell.Command /= Files.Commands.No_Command then
            Result := Command_Action (Cell.Command);
            return;
         end if;
      end if;
   end;

   --  The item rectangles, only once the header has not taken the press.
   declare
      Item_Layout : constant Files.Rendering.Layouts.Placed_Item_Layout :=
        Files.Rendering.Layouts.Shown_Item_Layout (Snapshot, Layout, Line_Height);
      Item_Index  : constant Natural := Files.Rendering.Hit.Item_At (Item_Layout, X, Y);
   begin
      if Item_Index /= 0 then
         --  Item_At answers the item's visible index; the rows (and their
         --  rectangles) also hold group headers, so look up its row position.
         Row := Files.Rendering.Layouts.Row_Position_Of (Snapshot, Item_Index);
         if Snapshot.Rename_Active
           and then Row /= 0
           and then Row <= Natural (Snapshot.Items.Length)
           and then Snapshot.Items.Element (Positive (Row)).Renaming
         then
            declare
               Item_Rect : constant Files.Rendering.Layouts.Item_Layout :=
                 Files.Rendering.Layouts.Cell_At (Item_Layout, Positive (Row));
               Snapshot_Item : constant Files.Rendering.Item_Snapshot :=
                 Snapshot.Items.Element (Positive (Row));
               Field_X : Natural;
               Field_W : Natural;
            begin
               Files.Rendering.Layouts.Rename_Field_Extent
                 (Item      => Item_Rect,
                  View_Mode => Snapshot.View_Mode,
                  Renaming  => True,
                  Field_X   => Field_X,
                  Field_W   => Field_W,
                  Line_Height => Item_Line);
               if Within (X, Field_X, Field_W) then
                  Result :=
                    Text_Click
                      (Files.UI_Types.Focus_Rename_Input,
                       Cursor_At
                         (Text        => Snapshot_Item.Rename_Value,
                          Text_X      => Field_X,
                          Click_X     => X,
                          Text_Width  => Field_W,
                          Focused     => Snapshot.Focus = Files.UI_Types.Focus_Rename_Input,
                          Caret       => Snapshot_Item.Rename_Cursor,
                          Line_Height => Item_Line),
                       Item_Index);
                  return;
               end if;
            end;
         end if;

         --  A folder's arrow, where folders open in place: it opens or closes
         --  the folder, which a click elsewhere on the row selects.
         if Files.Preference_Types."=" (Snapshot.View_Mode, Files.Preference_Types.Details)
           and then Snapshot.Folders_Open_In_Place
           and then Row in 1 .. Natural (Snapshot.Items.Length)
           and then Files.Types."=" (Snapshot.Items.Element (Positive (Row)).Kind, Files.Types.Directory_Item)
         then
            declare
               Item_Rect : constant Files.Rendering.Layouts.Item_Layout :=
                 Files.Rendering.Layouts.Cell_At (Item_Layout, Positive (Row));
               Arrow     : constant Natural := Files.Rendering.Layouts.Folder_Arrow_Width (Item_Line);
            begin
               if Item_Rect.Icon_X >= Arrow and then X >= Item_Rect.Icon_X - Arrow and then X < Item_Rect.Icon_X then
                  Result :=
                    (Kind         => Item_Click_Input_Action,
                     Item_Index   => Item_Index,
                     Activate     => False,
                     Folder_Arrow => True);
                  return;
               end if;
            end;
         end if;
         Result :=
           (Kind         => Item_Click_Input_Action,
            Item_Index   => Item_Index,
            Activate     => Activate,
            Folder_Arrow => False);
         return;
      end if;
   end;

   --  A press that reached here landed on empty main-grid space: every
   --  overlay, panel, toolbar/bottom-bar command, scrollbar, details header
   --  cell, and item hit-test above already returned. When it is inside the
   --  main view (and no bottom-bar sort menu is open, whose stray outside
   --  click still falls through here) it begins a rubber-band marquee whose
   --  origin and additive flag the shell tracks per frame; a press that never
   --  drags clears the selection on release unless Ctrl or Shift was held
   --  (Update_Marquee_Drag).
   if not Snapshot.Sort_Menu_Open
     and then Files.Rendering.Hit.On_Main_View (Layout, X, Y)
   then
      Result :=
        Marquee_Begin_Action
          (Origin_X => X,
           Origin_Y => Y,
           Additive =>
             Modifiers (Guikit.Input.Control_Key)
             or else Modifiers (Guikit.Input.Shift_Key));
      return;
   end if;
   Handled := False;
   Result := No_Action;
end Main_View_Click;

with Files.Preference_Types;
with Ada.Strings.Unbounded;

with Guikit.Layout;
with Guikit.Text_Fields;
with Files.Commands;
with Files.Rendering.Hit;
with Files.Rendering.Layouts;
with Files.Rendering.Layouts.Dialogs;

package body Files.Events is

   --  Translate a vertical scroll-wheel offset into an internal input action.
   --
   --  @param Y_Offset Positive GLFW-style wheel offsets scroll up; negative values scroll down.
   --  @return Internal scroll input action or no action when the offset is zero.
   function Translate_Scroll
     (Y_Offset : Integer)
      return Files.Input_Actions.Input_Action;

   use Ada.Strings.Unbounded;
   use Files.Input_Actions;
   use type Files.Commands.Command_Id;
   use type Files.Input_Actions.Input_Action_Kind;
   use type Files.UI_Types.Focus_Target;
   use type Guikit.Input.Key_Code;
   use type Guikit.Input.Modifier_Set;

   function No_Action return Input_Action is (Kind => No_Input_Action);

   function Command_Action
     (Command : Files.Commands.Command_Id)
      return Input_Action is
   begin
      return
        (Kind    => Command_Input_Action,
         Command => Command);
   end Command_Action;

   function Conflict_Action
     (Button : Conflict_Button_Kind)
      return Input_Action is
   begin
      return
        (Kind            => Conflict_Click_Input_Action,
         Conflict_Button => Button);
   end Conflict_Action;

   function Foreground_Job_Cancel_Action return Input_Action is (Kind => Foreground_Job_Cancel_Input_Action);

   function Foreground_Job_Pause_Action return Input_Action is (Kind => Foreground_Job_Pause_Input_Action);

   --  Build a label-picker swatch-choice action (No_Label clears the label).
   function Label_Choice_Action
     (Label : Files.Preference_Types.Color_Label)
      return Input_Action is
   begin
      return
        (Kind  => Label_Picker_Choice_Input_Action,
         Label => Label);
   end Label_Choice_Action;

   function Tree_Pick_Confirm_Action return Input_Action is (Kind => Tree_Pick_Confirm_Input_Action);

   function Scroll_Action
     (Target : Scroll_Target;
      Lines  : Integer)
      return Input_Action is
   begin
      return
        (Kind         => Scroll_Input_Action,
         Scroll_Lines => Lines,
         Scroll_Area  => Target,
         others       => <>);
   end Scroll_Action;

   function Scroll_Drag_Begin_Action
     (Target   : Scroll_Target;
      Anchor   : Integer)
      return Input_Action is
   begin
      return
        (Kind               => Scrollbar_Drag_Begin_Input_Action,
         Scroll_Area        => Target,
         Scroll_Drag_Anchor => Anchor,
         others             => <>);
   end Scroll_Drag_Begin_Action;

   --  The exact scroll adjustment for one paged step (a wheel notch or a
   --  scrollbar track click) of a region whose offset is bounded by Maximum.
   --  Raw can exceed Maximum after a resize; the adjustment folds that stale
   --  excess in, so a step can neither preserve nor be consumed by an
   --  invisible part of an old, smaller viewport.
   --
   --  @param Raw Region's stored scroll offset, possibly stale.
   --  @param Maximum Largest offset the region can take now.
   --  @param Step Offset units one step moves.
   --  @param Up True to step towards the top, False towards the bottom.
   --  @return Signed adjustment to apply to Raw; zero when nothing moves.
   function Paged_Adjustment
     (Raw     : Natural;
      Maximum : Natural;
      Step    : Natural;
      Up      : Boolean)
      return Integer
   is
      Current   : constant Natural := Natural'Min (Raw, Maximum);
      Requested : constant Natural :=
        (if Up
         then (if Step >= Current then 0 else Current - Step)
         elsif Step >= Maximum - Current then Maximum
         else Current + Step);
   begin
      return Integer (Requested) - Integer (Raw);
   end Paged_Adjustment;

   --  Build a details-header column-resize drag-begin action: the target
   --  column, the separator's x edge, and the column's width at drag start.
   --  The desktop shell owns the continuous drag, mirroring the scrollbar drag.
   --
   --  @param Column Optional detail column the drag resizes.
   --  @param Origin_X Separator's x edge at drag start.
   --  @param Origin_Width Column's effective width at drag start.
   --  @return Column-resize drag-begin input action.
   function Column_Resize_Begin_Action
     (Column       : Files.Preference_Types.Optional_Detail_Column;
      Origin_X     : Natural;
      Origin_Width : Natural)
      return Input_Action is
   begin
      return
        (Kind         => Column_Resize_Begin_Input_Action,
         Column       => Column,
         Origin_X     => Origin_X,
         Column_Width => Origin_Width,
         others       => <>);
   end Column_Resize_Begin_Action;

   --  Build a details-header column-reorder drag-begin action. The dragged
   --  column and the press x go in Column and Origin_X, and the column's sort
   --  command in Sort_Command so the shell can fall back
   --  to a sort when the press ends without crossing the drag threshold. The
   --  desktop shell owns the continuous drag, mirroring the resize drag.
   --
   --  @param Column Optional detail column being dragged.
   --  @param Origin_X Pointer x when the press began.
   --  @param Sort_Command Sort command for a plain click on the column.
   --  @return Column-reorder drag-begin input action.
   function Column_Reorder_Begin_Action
     (Column       : Files.Preference_Types.Optional_Detail_Column;
      Origin_X     : Natural;
      Sort_Command : Files.Commands.Command_Id)
      return Input_Action is
   begin
      return
        (Kind         => Column_Reorder_Begin_Input_Action,
         Sort_Command => Sort_Command,
         Column       => Column,
         Origin_X     => Origin_X,
         others       => <>);
   end Column_Reorder_Begin_Action;

   --  Build a marquee (rubber-band) drag-begin action from the press point and
   --  whether it adds to the selection (Ctrl or Shift held at press). The desktop shell owns
   --  the continuous drag, mirroring the scrollbar and column drags.
   --
   --  @param Origin_X Press-point x coordinate in framebuffer pixels.
   --  @param Origin_Y Press-point y coordinate in framebuffer pixels.
   --  @param Additive True when the marquee unions with the prior selection.
   --  @return Marquee drag-begin input action.
   function Marquee_Begin_Action
     (Origin_X : Natural;
      Origin_Y : Natural;
      Additive : Boolean)
      return Input_Action is
   begin
      return
        (Kind     => Marquee_Begin_Input_Action,
         Origin_X => Origin_X,
         Origin_Y => Origin_Y,
         Additive => Additive,
         others   => <>);
   end Marquee_Begin_Action;

   function Saturating_Negated_Triple (Value : Integer) return Integer is
   begin
      if Value = 0 then
         return 0;
      elsif Value > 0 then
         if Value > Integer'Last / 3 then
            return Integer'First;
         else
            return -(Value * 3);
         end if;
      elsif Value < Integer'First / 3 then
         return Integer'Last;
      else
         return (-Value) * 3;
      end if;
   end Saturating_Negated_Triple;

   function Translate_Key
     (Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Input_Action
 is separate;

   --  Where the owner or group being edited is drawn, not Present when
   --  neither is.
   function Edited_Ownership
     (Snapshot : Files.Rendering.View_Snapshot;
      Frame    : Files.Rendering.Frame_Commands)
      return Files.Rendering.Ownership_Hit_Region is
   begin
      if Natural (Snapshot.Selected_Info.Length) = 1 then
         for Region of Frame.Ownership_Hits loop
            if (if Region.Is_Group then Snapshot.Selected_Info.First_Element.Group_Editing
                else Snapshot.Selected_Info.First_Element.Owner_Editing)
            then
               return Region;
            end if;
         end loop;
      end if;
      return (others => <>);
   end Edited_Ownership;

   function Translate_Click
     (Snapshot    : Files.Rendering.View_Snapshot;
      Frame       : Files.Rendering.Frame_Commands;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Activate    : Boolean := False;
      Modifiers   : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Line_Height : Positive)
      return Input_Action
 is separate;

   function Translate_Scroll
     (Y_Offset : Integer)
      return Input_Action is
      Lines : constant Integer := Saturating_Negated_Triple (Y_Offset);
   begin
      if Y_Offset = 0 then
         return No_Action;
      end if;

      return Scroll_Action (No_Scroll_Target, Lines);
   end Translate_Scroll;

   function Translate_Scroll_At
     (Snapshot    : Files.Rendering.View_Snapshot;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Y_Offset    : Integer;
      Line_Height : Positive)
      return Input_Action
 is separate;

   --  The text of a field selected up to the pointer, or to the field's
   --  nearer end when the pointer is past it. View is how the field is
   --  scrolled as it is drawn.
   function Text_Drag
     (Target      : Files.UI_Types.Focus_Target;
      Item_Index  : Natural;
      Raw         : String;
      View        : Guikit.Text_Fields.View;
      Field_X     : Natural;
      Field_W     : Natural;
      X           : Natural;
      Line_Height : Positive)
      return Input_Action
   is
      Past : constant Natural := Natural'Min (X, Field_X + Field_W);
   begin
      return
        (Kind             => Text_Click_Input_Action,
         Field_Item       => Item_Index,
         Focus_Target     => Target,
         Cursor_Position  =>
           Guikit.Text_Fields.Cursor_At
             (Raw,
              Skip_Bytes  => View.Skip_Bytes,
              Click_X     => (if Past <= Field_X then 0 else Past - Field_X),
              Field_Width => (if Field_W = 0 then Natural'Last else Field_W),
              Line_Height => Line_Height,
              Cut_Columns => View.Cut_Columns),
         Extend_Selection => True,
         Select_Word      => False);
   end Text_Drag;

   function Field_Drag_Action
     (Snapshot    : Files.Rendering.View_Snapshot;
      Frame       : Files.Rendering.Frame_Commands;
      Target      : Files.UI_Types.Focus_Target;
      X           : Natural;
      Width       : Natural;
      Line_Height : Positive)
      return Input_Action
   is
      function Drag
        (Text   : Unbounded_String;
         Region : Files.Rendering.Layouts.Field_Text_Region)
         return Input_Action
      is
        (Text_Drag
           (Target, 0, To_String (Text),
            (if Snapshot.Focus = Target
             then Files.Rendering.Layouts.Field_View
                    (To_String (Text), Snapshot.Text_Cursor_Position, Region.Width, Line_Height)
             else (others => <>)),
            Region.X, Region.Width, X, Line_Height));

      Toolbar : constant Guikit.Layout.Toolbar_Layout := Files.Rendering.Layouts.Main_Toolbar (Width, Line_Height);
   begin
      case Target is
         when Files.UI_Types.Focus_Path_Input =>
            return Drag
              (Snapshot.Path_Input_Text,
               Files.Rendering.Layouts.Path_Field_Text_Region (Toolbar, Width, Line_Height));
         when Files.UI_Types.Focus_Filter_Input =>
            return Drag (Snapshot.Filter_Text, Files.Rendering.Layouts.Filter_Field_Text_Region (Toolbar, Line_Height));
         when Files.UI_Types.Focus_Preview_Search =>
            return Drag
              (Snapshot.Quick_Look.Search_Text,
               Files.Rendering.Layouts.Dialogs.Preview_Search_Region (Width, Line_Height));
         when Files.UI_Types.Focus_Ownership_Input =>
            declare
               Region : constant Files.Rendering.Ownership_Hit_Region := Edited_Ownership (Snapshot, Frame);
            begin
               --  It is drawn from its start, never scrolled.
               return
                 (if Region.Present
                  then Text_Drag
                         (Target, 0, To_String (Snapshot.Selected_Info.First_Element.Ownership_Buffer),
                          (others => <>), Region.X, Region.Width, X, Line_Height)
                  else No_Action);
            end;
         when others =>
            return No_Action;
      end case;
   end Field_Drag_Action;

   function Rename_Drag_Action
     (Snapshot    : Files.Rendering.View_Snapshot;
      Item_Index  : Natural;
      X           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Input_Action
   is
      Row : constant Natural :=
        (if Item_Index = 0 or else not Snapshot.Rename_Active then 0
         else Files.Rendering.Layouts.Row_Position_Of (Snapshot, Item_Index));
   begin
      if Row = 0
        or else Row > Natural (Snapshot.Items.Length)
        or else not Snapshot.Items.Element (Row).Renaming
      then
         return (Kind => No_Input_Action);
      end if;

      declare
         Layout  : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Width, Height, Line_Height);
         Cell    : constant Files.Rendering.Layouts.Item_Layout :=
           Files.Rendering.Layouts.Cell_At
             (Files.Rendering.Layouts.Shown_Item_Layout (Snapshot, Layout, Line_Height), Row);
         Item    : constant Files.Rendering.Item_Snapshot := Snapshot.Items.Element (Row);
         Raw     : constant String := To_String (Item.Rename_Value);
         --  The items' text is sized with their icons.
         Item_Line : constant Positive :=
           Files.Rendering.Item_Line_Height (Line_Height, Snapshot.View_Mode, Snapshot.Icon_Zoom);
         Field_X : Natural;
         Field_W : Natural;
      begin
         --  A row scrolled out of sight has no field to measure against.
         if Cell.Width = 0 then
            return (Kind => No_Input_Action);
         end if;
         Files.Rendering.Layouts.Rename_Field_Extent
           (Item        => Cell,
            View_Mode   => Snapshot.View_Mode,
            Renaming    => True,
            Field_X     => Field_X,
            Field_W     => Field_W,
            Line_Height => Item_Line);
         return Text_Drag
           (Files.UI_Types.Focus_Rename_Input, Item_Index, Raw,
            --  As the field is drawn: scrolled to keep its caret in sight.
            Files.Rendering.Layouts.Field_View (Raw, Item.Rename_Cursor, Field_W, Item_Line),
            Field_X, Field_W, X, Item_Line);
      end;
   end Rename_Drag_Action;

   function Translate_Right_Click
     (Snapshot    : Files.Rendering.View_Snapshot;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Input_Action
   is separate;

   function Translate_Field_Request
     (Node_X      : Natural;
      Node_Y      : Natural;
      Node_W      : Natural;
      Node_H      : Natural;
      Width       : Natural;
      Toolbar_Top : Natural;
      Line_Height : Positive)
      return Input_Action
   is separate;

end Files.Events;

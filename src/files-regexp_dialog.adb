with Guikit.Bidi;
with Guikit.Layout;
with Guikit.Text_Fields;

package body Files.Regexp_Dialog is

   use Ada.Strings.Unbounded;
   use Files.Regexp_Forms;

   procedure List (Item : in out Dialog) is
   begin
      Guikit.Row_Form.Set_Rows (Item.Form, Rows_Of (Item.Draft, Item.Tried_On));
   end List;

   --  Follow what was changed in the form.
   function Followed (Item : in out Dialog) return Outcome is
      use type Guikit.Row_Form.Change_Kind;
      What   : constant Guikit.Row_Form.Change := Guikit.Row_Form.Take_Change (Item.Form);
      Focus  : Unbounded_String;
      Answer : Outcome;
   begin
      Follow (Item.Draft, What, Focus, Answer);
      if What.Kind /= Guikit.Row_Form.Nothing then
         List (Item);
         if Length (Focus) > 0 then
            Guikit.Row_Form.Focus_On (Item.Form, To_String (Focus));
         end if;
      end if;
      return Answer;
   end Followed;

   procedure Start
     (Item          : in out Dialog;
      Text          : String;
      Is_Expression : Boolean;
      Tried_On      : Guikit.Regexp_Builder.Samples) is
   begin
      Item :=
        (Open     => True,
         Draft    => Draft_For (Text, Is_Expression),
         Tried_On => Tried_On,
         others   => <>);
      List (Item);
      Guikit.Row_Form.Focus_On (Item.Form, First_Field (Item.Draft));
   end Start;

   --  The field with the keyboard is now Field.
   procedure Take_Field (Item : in out Dialog; Field : Guikit.Text_Fields.Field_State) is
      Ignored : Outcome;
      pragma Unreferenced (Ignored);
   begin
      if Field.Text /= Guikit.Row_Form.Focused_Text (Item.Form).Text then
         Guikit.Row_Form.Set_Text (Item.Form, To_String (Field.Text));
         Ignored := Followed (Item);  --  a typed text only goes on
      end if;
      Guikit.Row_Form.Select_Text (Item.Form, Field);
   end Take_Field;

   procedure Type_Text (Item : in out Dialog; Text : String) is
      Field : Guikit.Text_Fields.Field_State := Guikit.Row_Form.Focused_Text (Item.Form);
   begin
      if Guikit.Row_Form.List_Is_Open (Item.Form) then
         Guikit.Row_Form.Type_In_List (Item.Form, Text);
      elsif Guikit.Row_Form.In_Text (Item.Form) and then Text /= "" then
         Guikit.Text_Fields.Insert (Field, Text);
         Take_Field (Item, Field);
      end if;
   end Type_Text;

   function Press_Key
     (Item      : in out Dialog;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Outcome
   is
      use Guikit.Input;
      Control : constant Boolean := Control_Only (Modifiers);
      By_Word : constant Boolean := Modifiers (Control_Key);
      Extend  : constant Boolean := Modifiers (Shift_Key);
      Field   : Guikit.Text_Fields.Field_State;
   begin
      if Key = Key_Escape and then Modifiers = No_Modifiers then
         if Guikit.Row_Form.List_Is_Open (Item.Form) then
            --  The list alone; the next press closes the helper.
            Guikit.Row_Form.Close_List (Item.Form);
            return Goes_On;
         end if;
         return Cancelled;
      elsif Guikit.Row_Form.Handle_Key (Item.Form, Key, Modifiers) then
         return Followed (Item);
      elsif not Guikit.Row_Form.In_Text (Item.Form) or else Modifiers (Alt_Key) or else Modifiers (Meta_Key) then
         return Goes_On;
      end if;
      Field := Guikit.Row_Form.Focused_Text (Item.Form);
      case Key is
         when Key_Return =>
            return (if Modifiers = No_Modifiers and then Is_Right (Item.Draft) then Accepted else Goes_On);
         when Key_Backspace | Key_Delete =>
            if not Extend then
               Guikit.Text_Fields.Delete (Field, Backward => Key = Key_Backspace, By_Word => By_Word);
            end if;
         when Key_Left | Key_Right =>
            Guikit.Text_Fields.Place_Caret
              (Field,
               Guikit.Bidi.Caret_Step
                 (To_String (Field.Text), Field.Cursor, Rightward => Key = Key_Right, By_Word => By_Word),
               Extend => Extend);
         when Key_Home =>
            Guikit.Text_Fields.Place_Caret (Field, 0, Extend => Extend);
         when Key_End =>
            Guikit.Text_Fields.Place_Caret (Field, Length (Field.Text), Extend => Extend);
         when Key_A =>
            if Control then
               Guikit.Text_Fields.Choose_All (Field);
            end if;
         when Key_C | Key_X | Key_Insert =>
            if Control and then Guikit.Text_Fields.Selected_Text (Field) /= "" then
               Item.Copied := To_Unbounded_String (Guikit.Text_Fields.Selected_Text (Field));
               if Key = Key_X then
                  Guikit.Text_Fields.Insert (Field, "");
               end if;
            end if;
         when others =>
            null;
      end case;
      Take_Field (Item, Field);
      return Goes_On;
   end Press_Key;

   function Click
     (Item        : in out Dialog;
      Area        : Panel;
      Line_Height : Positive;
      X           : Integer;
      Y           : Integer;
      Clicks      : Positive;
      Extend      : Boolean)
      return Outcome
   is
      Close  : constant Guikit.Layout.Close_Button_Layout :=
        Guikit.Layout.Panel_Close_Button (Area.X, Area.Y, Area.Width, Area.Height, Line_Height);
      Drawn  : constant Guikit.Text_Fields.Drawn_Field := Guikit.Row_Form.Drawn_Text (Item.Form);
      In_One : constant Boolean :=
        Guikit.Row_Form.In_Text (Item.Form) and then not Guikit.Row_Form.List_Is_Open (Item.Form)
        and then Guikit.Text_Fields.Contains (Drawn, X, Y);
   begin
      if Close.Visible and then X >= Close.X and then X - Close.X < Close.Width
        and then Y >= Close.Y and then Y - Close.Y < Close.Height
      then
         return Cancelled;
      end if;
      declare
         On_Bar : Boolean;
      begin
         Guikit.Row_Form.Press_Scrollbar (Item.Form, X, Y, On_Bar);
         if On_Bar then
            Item.Scrolling := True;
            return Goes_On;
         end if;
      end;
      if In_One then
         declare
            Field : Guikit.Text_Fields.Field_State := Guikit.Row_Form.Focused_Text (Item.Form);
            Caret : constant Natural := Guikit.Text_Fields.Cursor_At (Drawn, To_String (Field.Text), X);
         begin
            if Clicks = 1 then
               Guikit.Text_Fields.Place_Caret (Field, Caret, Extend => Extend);
               Item.Selecting := True;
               Item.Press_X := X;
            elsif Clicks = 2 then
               Guikit.Text_Fields.Choose_Word (Field, Caret);
            else
               Guikit.Text_Fields.Choose_All (Field);
            end if;
            Guikit.Row_Form.Select_Text (Item.Form, Field);
         end;
         return Goes_On;
      end if;
      return (if Guikit.Row_Form.Click (Item.Form, X, Y) then Followed (Item) else Goes_On);
   end Click;

   procedure Drag_To (Item : in out Dialog; X, Y : Integer) is
      Field : Guikit.Text_Fields.Field_State;
   begin
      if Item.Scrolling then
         Guikit.Row_Form.Drag_Scrollbar (Item.Form, Y);
      elsif Item.Selecting and then X /= Item.Press_X then
         --  From here on back to where it was pressed too.
         Item.Press_X := Integer'First;
         Field := Guikit.Row_Form.Focused_Text (Item.Form);
         Guikit.Text_Fields.Place_Caret
           (Field,
            Guikit.Text_Fields.Cursor_At (Guikit.Row_Form.Drawn_Text (Item.Form), To_String (Field.Text), X),
            Extend => True);
         Guikit.Row_Form.Select_Text (Item.Form, Field);
      end if;
   end Drag_To;

   procedure Draw
     (Item        : in out Dialog;
      Area        : Panel;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Line_Height : Positive;
      Hover_X     : Integer;
      Hover_Y     : Integer;
      Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector)
   is
      Boxes : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Words : Guikit.Draw.Text_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
   begin
      Files.Regexp_Forms.Draw
        (Item.Form, Area.X, Area.Y, Area.Width, Area.Height, Clip_Width, Clip_Height, Line_Height,
         Focused => True, Hover_X => Hover_X, Hover_Y => Hover_Y,
         Rectangles => Boxes, Text => Words, Accessibility => Nodes);
      Rectangles.Append (Boxes);
      Text.Append (Words);
   end Draw;

end Files.Regexp_Dialog;

separate (Files.Application.Windows.Smoke.Drive_Settings_Keys)
   procedure Check_Dropdown is
      use type Guikit.Draw.Accessibility_Role;

      --  The first node of a role in the frame shown (the last with Last).
      function Shown_Node
        (Role : Guikit.Draw.Accessibility_Role;
         Last : Boolean := False) return Guikit.Draw.Accessibility_Node
      is
         Found : Guikit.Draw.Accessibility_Node;
      begin
         for Node of Runtime.Shown_Frame.Accessibility loop
            if Node.Role = Role and then Node.Width > 0 then
               Found := Node;
               exit when not Last;
            end if;
         end loop;
         return Found;
      end Shown_Node;

      procedure Click_On (Node : Guikit.Draw.Accessibility_Node) is
      begin
         Expect (Node.Width > 0);
         Click_At (Node.X + Node.Width / 2, Node.Y + Node.Height / 2);
         Render_Window (Runtime);
      end Click_On;

      function Listed return Boolean is (Files.Model.Settings_Pane.List_Is_Open (Runtime.Model));
      function Value return String is (Files.Model.Settings_Pane.Focused_Value (Runtime.Model));
   begin
      --  The font is among the third section's, the appearance.
      Press (Guikit.Input.Key_Tab, Ctrl);
      Press (Guikit.Input.Key_Tab, Ctrl);
      for Attempt in 1 .. 50 loop
         exit when Files.Model.Settings_Pane.Focused_Kind (Runtime.Model) = Guikit.Settings_Panel.Dropdown;
         Press (Guikit.Input.Key_Tab);
      end loop;
      Expect (Files.Model.Settings_Pane.Focused_Kind (Runtime.Model) = Guikit.Settings_Panel.Dropdown);
      declare
         Before : constant String := Value;
      begin
         --  Opened and moved through by keys: nothing changes, and Escape
         --  closes the list alone.
         Press (Guikit.Input.Key_Space, Typed => " ");
         Expect (Listed);
         Press (Guikit.Input.Key_Down);
         Expect (Listed and then Value = Before);
         Press (Guikit.Input.Key_Escape);
         Expect (not Listed and then Open and then Value = Before);

         --  Opened by the mouse, and an option chosen where it is drawn:
         --  the window's text is drawn in it at once.
         Click_On (Shown_Node (Guikit.Draw.Role_Combo_Box));
         Expect (Listed);
         Click_On (Shown_Node (Guikit.Draw.Role_List_Item, Last => True));
         Expect (not Listed and then Value /= Before);
         Expect (Files.Model.Last_Error_Key (Runtime.Model) = "");

         --  And back by Home and Enter: automatic, the first.
         Press (Guikit.Input.Key_Return);
         Press (Guikit.Input.Key_Home);
         Press (Guikit.Input.Key_Return);
         Expect (not Listed and then Value = "");
      end;
      Press (Guikit.Input.Key_Tab, Ctrl_Shift);
      Press (Guikit.Input.Key_Tab, Ctrl_Shift);
   end Check_Dropdown;

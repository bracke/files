with Files.Input_Actions;
with Files.Preference_Types;
with Files.Rendering.Layouts;
separate (Files_Suite.Rendering)
   --  With two tabs the toolbar is the same one, the tab bar's height lower:
   --  every node drawn in it and what a click on each of its points does.
   procedure Test_Toolbar_Moves_Under_Tabs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Input_Actions.Input_Action;
      Width  : constant := 1_000;
      Height : constant := 600;
      LH     : constant := 20;
      Plain  : constant View_Snapshot := Sample_Snapshot (6, Files.Preference_Types.Details);
      Tabbed : View_Snapshot := Plain;
      Foot   : constant Natural := Files.Rendering.Layouts.Toolbar_Height (LH);
      Down   : Natural;
      Nodes, Fields, Acting : Natural := 0;
   begin
      Tabbed.Tab_Names.Append (To_Unbounded_String ("one"));
      Tabbed.Tab_Names.Append (To_Unbounded_String ("two"));
      Tabbed.Active_Tab := 2;
      Down := Files.Rendering.Layouts.Toolbar_Y
        (Files.Rendering.Layouts.Calculate_Layout (Tabbed, Width, Height, LH));
      Assert (Down > 0, "the toolbar leaves room for the tabs");
      declare
         Plain_Frame  : constant Frame_Commands := Build_Frame_Commands (Plain, Width, Height, LH);
         Tabbed_Frame : constant Frame_Commands := Build_Frame_Commands (Tabbed, Width, Height, LH);

         function Click (Tabs : Boolean; X, Y : Natural) return Files.Input_Actions.Input_Action is
           (Files.Events.Translate_Click
              ((if Tabs then Tabbed else Plain), (if Tabs then Tabbed_Frame else Plain_Frame),
               X, Y, Width, Height, Line_Height => LH));
      begin
         for Node of Plain_Frame.Accessibility loop
            if Node.Role /= Guikit.Draw.Role_Window and then Node.Y < Foot then
               Nodes := Nodes + 1;
               Assert
                 ((for some Moved of Tabbed_Frame.Accessibility =>
                     Moved.Role = Node.Role and then Moved.Name = Node.Name
                     and then Moved.X = Node.X and then Moved.Y = Node.Y + Down
                     and then Moved.Width = Node.Width and then Moved.Height = Node.Height),
                  To_String (Node.Name) & " is drawn under the tabs");
               if Node.Role = Guikit.Draw.Role_Text_Input then
                  Fields := Fields + 1;
                  Assert
                    (Files.Events.Translate_Field_Request
                       (Node.X, Node.Y + Down, Node.Width, Node.Height, Width, Down, LH).Kind
                     = Files.Input_Actions.Command_Input_Action,
                     To_String (Node.Name) & " is focused by a request where it is drawn");
               end if;
            end if;
         end loop;
         Assert (Nodes > 8 and then Fields = 2, "the buttons and both fields were compared");

         for Row in 0 .. (Foot - 1) / 4 loop
            for Column in 0 .. (Width - 1) / 5 loop
               declare
                  Was : constant Files.Input_Actions.Input_Action := Click (False, Column * 5, Row * 4);
               begin
                  Assert
                    (Click (True, Column * 5, Row * 4 + Down) = Was,
                     "a click at" & Natural'Image (Column * 5) & "," & Natural'Image (Row * 4)
                     & " of the toolbar does the same with tabs");
                  if Was.Kind /= Files.Input_Actions.No_Input_Action then
                     Acting := Acting + 1;
                  end if;
               end;
            end loop;
         end loop;
         Assert (Acting > 100, "the points compared include the toolbar's controls");
      end;
   end Test_Toolbar_Moves_Under_Tabs;

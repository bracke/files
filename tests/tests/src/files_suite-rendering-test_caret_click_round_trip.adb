with Files.Preference_Types;
with Files.Input_Actions;
separate (Files_Suite.Rendering)
   --  The caret renderer and the click hit-test measure text with one shared
   --  advance width, so a click at the pixel a caret draws for cursor k must
   --  resolve back to cursor k.
   procedure Test_Caret_Click_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      type Zooms is array (Positive range <>) of Positive;
      Snapshot : View_Snapshot := Sample_Snapshot (4, Files.Preference_Types.Details);
      CX, CY, CW, CH : Natural;
      Found          : Boolean;
   begin
      declare
         Item : Item_Snapshot := Snapshot.Items.Element (1);
      begin
         Item.Selected := True;
         Item.Renaming := True;
         Item.Rename_Value := To_Unbounded_String ("abcdef");
         Item.Rename_Cursor := 3;
         Snapshot.Items.Replace_Element (1, Item);
      end;
      Snapshot.Selected_Count := 1;
      Snapshot.Rename_Active := True;
      Snapshot.Focus := Files.UI_Types.Focus_Rename_Input;

      --  At every zoom: the field is measured by the size it is drawn in.
      for Zoom of Zooms'(100, 50, 140, 200) loop
         Snapshot.Icon_Zoom := Zoom;
         declare
            Frame : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 800, 20);
         begin
            Find_Caret (Frame, CX, CY, CW, CH, Found);
            Assert (Found, "the focused rename row draws a caret");
            declare
               Action : constant Files.Input_Actions.Input_Action :=
                 Files.Events.Translate_Click
                   (Snapshot, Frame,
                    X      => CX,
                    Y      => CY + CH / 2,
                    Width  => 1000,
                    Height => 800, Line_Height => 20);
            begin
               Files_Suite.Support.Assert_Equal
                 (Action.Kind,
                  Files.Input_Actions.Text_Click_Input_Action,
                  "clicking the rename field produces a text-click action");
               Files_Suite.Support.Assert_Equal
                 (Action.Focus_Target,
                  Files.UI_Types.Focus_Rename_Input,
                  "the click targets the rename input");
               Files_Suite.Support.Assert_Equal
                 (Action.Cursor_Position,
                  3,
                  "the click at the caret pixel resolves back to the drawn cursor index");
               Files_Suite.Support.Assert_Equal (Action.Field_Item, 1, "the click carries the clicked row index");
            end;

            --  The pointer dragged on from that press selects up to where it
            --  is, and up to the name's end once it is past the field.
            declare
               Drag : constant Files.Input_Actions.Input_Action :=
                 Files.Events.Rename_Drag_Action (Snapshot, 1, CX, 1000, 800, Line_Height => 20);
               Far  : constant Files.Input_Actions.Input_Action :=
                 Files.Events.Rename_Drag_Action (Snapshot, 1, 999, 1000, 800, Line_Height => 20);
               Gone : constant Files.Input_Actions.Input_Action :=
                 Files.Events.Rename_Drag_Action (Snapshot, 2, CX, 1000, 800, Line_Height => 20);
            begin
               Assert (Drag.Extend_Selection and then Drag.Cursor_Position = 3 and then Drag.Field_Item = 1,
                       "a drag at the caret's pixel extends the selection to the caret's offset");
               Assert (Far.Extend_Selection and then Far.Cursor_Position = 6,
                       "a drag past the field selects to the name's end:" & Far.Cursor_Position'Image);
               Files_Suite.Support.Assert_Equal
                 (Gone.Kind, Files.Input_Actions.No_Input_Action, "an item not being renamed has no text to select");
            end;

            --  Selected text is drawn highlighted behind the name.
            declare
               Selecting : View_Snapshot := Snapshot;
               Item      : Item_Snapshot := Selecting.Items.Element (1);
            begin
               Item.Rename_Anchor := 0;
               Selecting.Items.Replace_Element (1, Item);
               Assert
                 (Natural (Build_Frame_Commands (Selecting, 1000, 800, 20).Rectangles.Length)
                  = Natural (Frame.Rectangles.Length) + 1,
                  "a selection adds its highlight to the frame");
            end;
         end;
      end loop;

      --  The path field's: a drag selects up to the caret's pixel, or to the
      --  path's end past the field, and what is selected is highlighted.
      Snapshot.Items (1).Renaming := False;
      Snapshot.Rename_Active := False;
      Snapshot.Focus := Files.UI_Types.Focus_Path_Input;
      Snapshot.Path_Input_Text := To_Unbounded_String ("/usr/share");
      Snapshot.Text_Cursor_Position := 5;
      Snapshot.Text_Selected_From := 5;
      Snapshot.Text_Selected_To := 5;
      declare
         Frame : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 800, 20);
         Drag  : Files.Input_Actions.Input_Action;
      begin
         Find_Caret (Frame, CX, CY, CW, CH, Found);
         Assert (Found, "the focused path field draws a caret");
         Drag := Files.Events.Field_Drag_Action (Snapshot, Frame, Files.UI_Types.Focus_Path_Input, CX, 1000, 20);
         Assert (Drag.Extend_Selection and then Drag.Cursor_Position = 5,
                 "a drag at the caret's pixel selects up to it:" & Drag.Cursor_Position'Image);
         Drag := Files.Events.Field_Drag_Action (Snapshot, Frame, Files.UI_Types.Focus_Path_Input, 999, 1000, 20);
         Assert (Drag.Cursor_Position = 10, "a drag past the field selects to the path's end");
         Files_Suite.Support.Assert_Equal
           (Files.Events.Field_Drag_Action (Snapshot, Frame, Files.UI_Types.Focus_Ownership_Input, CX, 1000, 20).Kind,
            Files.Input_Actions.No_Input_Action, "no owner being edited, none is selected");
         Snapshot.Text_Selected_To := 10;
         Assert
           (Natural (Build_Frame_Commands (Snapshot, 1000, 800, 20).Rectangles.Length)
            = Natural (Frame.Rectangles.Length) + 1,
            "the path's selected text is highlighted");
      end;
   end Test_Caret_Click_Round_Trip;

with Files.UI_Types;
with Files.Input_Actions;
with Ada.Real_Time;
with Files.Application.Window_Policy;
with Guikit.Settings_Panel;

separate (Files_Suite.Interaction)
   --  The window layer's decisions, without a window: which held keys
   --  repeat, the framebuffer ratio and the text size it gives, what an
   --  assistive technology's request does, and when a wheel zoom is saved.
   procedure Test_Window_Policy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package P renames Files.Application.Window_Policy;
      use type Ada.Real_Time.Time;
      Now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Sort_By_Size : constant Files.Commands.Command_Id := Files.Commands.Sort_Command (Files.Types.Sort_Size);

      --  The dragged item's index by its path, as the model would answer
      --  after a refresh moved "/b" to the first row and dropped "/gone".
      function Index_Of (Path : String) return Natural is
        (if Path = "/b" then 1 elsif Path = "/a" then 2 else 0);
   begin
      Assert (P.Key_Repeats (Guikit.Input.Key_Down) and then P.Key_Repeats (Guikit.Input.Key_Backspace)
              and then P.Key_Repeats (Guikit.Input.Key_Equal),
              "moving, deleting and zooming keys repeat");
      Assert (not P.Key_Repeats (Guikit.Input.Key_Return) and then not P.Key_Repeats (Guikit.Input.Key_Space)
              and then not P.Key_Repeats (Guikit.Input.Key_A),
              "a held Enter, Space or letter acts once");

      --  The display's scale: the framebuffer's ratio where it is larger
      --  than the window (not doubled by the content scale saying the same),
      --  the content scale where the two are the same size.
      Assert (P.Display_Scale (1600, 800, 2.0, 1.0) = 2.0, "a 2x framebuffer is not scaled again by its content scale");
      Assert (P.Display_Scale (800, 800, 1.5, 1.0) = 1.5, "a same-size framebuffer at 150% draws at 1.5");
      Assert (P.Display_Scale (800, 800, 1.0, 1.5) = 1.0, "and at 1.0 when the display is not scaled");
      Assert (P.Display_Scale (800, 800, 2.0, 1.5) = 2.0, "moved to a 200% display, the new content scale applies");
      Assert (P.Display_Scale (800, 800, 0.5, 1.0) = 1.0, "never below 1");
      Assert (P.Display_Scale (800, 800, 12.0, 1.0) = 8.0, "never above 8");
      Assert (P.Display_Scale (0, 800, 1.5, 1.25) = 1.25, "an unknown framebuffer keeps the scale in use");
      Files_Suite.Support.Assert_Equal (P.Scaled_Font_Size (16, 2.0), 32, "text is drawn at the ratio");
      Files_Suite.Support.Assert_Equal (P.Scaled_Font_Size (16, 1.25), 20, "a fractional scale too");

      declare
         Item   : constant Files.Input_Actions.Input_Action :=
           (Kind => Files.Input_Actions.Item_Click_Input_Action, Item_Index => 3, others => <>);
         Header : constant Files.Input_Actions.Input_Action :=
           (Kind => Files.Input_Actions.Column_Reorder_Begin_Input_Action, Sort_Command => Sort_By_Size, others => <>);
         Fixed  : constant Files.Input_Actions.Input_Action :=
           (Kind => Files.Input_Actions.Column_Reorder_Begin_Input_Action, others => <>);
         Opened : constant Files.Input_Actions.Input_Action := P.Accessibility_Action (Item, Activate => True);
         Picked : constant Files.Input_Actions.Input_Action := P.Accessibility_Action (Item, Activate => False);
         Sorted : constant Files.Input_Actions.Input_Action := P.Accessibility_Action (Header, Activate => True);
      begin
         Assert (Opened.Kind = Files.Input_Actions.Item_Click_Input_Action and then Opened.Activate,
                 "Activate on an item opens it, as a double-click does");
         Assert (not Picked.Activate, "Select or Focus only selects it");
         Assert (Sorted.Kind = Files.Input_Actions.Command_Input_Action and then Sorted.Command = Sort_By_Size,
                 "a header cell sorts by its column instead of arming a drag");
         Assert (P.Accessibility_Action (Fixed, Activate => True).Kind = Files.Input_Actions.No_Input_Action,
                 "a header that does not sort does nothing");
         Assert (P.Accessibility_Action
                   ((Kind => Files.Input_Actions.Zoom_Slider_Begin_Input_Action, others => <>), Activate => True).Kind
                 = Files.Input_Actions.No_Input_Action,
                 "nor does the zoom slider, whose value is set instead");
      end;

      Assert (P.Activation_Presses_Space (True, Files.UI_Types.Focus_Settings_Input, Guikit.Settings_Panel.Toggle),
              "activating a focused toggle presses Space");
      Assert (not P.Activation_Presses_Space (False, Files.UI_Types.Focus_Settings_Input, Guikit.Settings_Panel.Toggle),
              "selecting it does not");
      Assert (not P.Activation_Presses_Space (True, Files.UI_Types.Focus_None, Guikit.Settings_Panel.Toggle),
              "nor does activating anything else");

      Assert (not P.Held_Save_Due (True, False, False, Now, Now), "a zoom still moving is not saved");
      Assert (P.Held_Save_Due (True, False, False, Now + P.Held_Save_Delay, Now), "it is once the wheel has rested");
      Assert (P.Held_Save_Due (True, True, True, Now, Now), "or at once when another input comes first");
      Assert (not P.Held_Save_Due (False, True, False, Now, Now), "and never when nothing is deferred");
      Assert (not P.Held_Save_Due (True, False, True, Now + P.Held_Save_Delay, Now),
              "a key still held waits for a repeat that may yet come");
      Assert (P.Held_Save_Due (True, False, True, Now + P.Held_Settings_Timeout, Now),
              "and saves once one has not come for the timeout (a missed release)");

      --  Memory is given back once the start has settled, then now and then
      --  while windows work.
      Assert (not P.Memory_Return_Due (Now, Now, Now, First => True), "nothing is given back while starting");
      Assert (P.Memory_Return_Due (Now + P.Memory_Settle_Delay, Now, Now, First => True),
              "it is once the start has settled, whatever was drawn since");
      Assert (not P.Memory_Return_Due (Now + P.Memory_Settle_Delay, Now + P.Memory_Settle_Delay, Now, First => False),
              "work soon after keeps its memory a while");
      Assert (P.Memory_Return_Due (Now + P.Memory_Return_Interval, Now + P.Memory_Settle_Delay, Now, First => False),
              "and gives it back later, though still drawing");
      Assert (not P.Memory_Return_Due (Now + P.Memory_Return_Interval, Now, Now, First => False),
              "a window that drew nothing since has nothing to give back");
      Assert (not P.Memory_Return_Due (Now, Now, Ada.Real_Time.Time_Last, First => True),
              "at the clock's end it never raises");

      --  A type-ahead prefix ends after a pause in typing, and only one
      --  being typed does.
      Assert (not P.Type_Ahead_Expired (True, Now, Now), "a prefix just typed stands");
      Assert (not P.Type_Ahead_Expired (True, Now + Ada.Real_Time.Milliseconds (500), Now),
              "and through a short pause");
      Assert (P.Type_Ahead_Expired (True, Now + P.Type_Ahead_Timeout, Now), "it expires after the timeout");
      Assert (not P.Type_Ahead_Expired (False, Now + P.Type_Ahead_Timeout, Now), "with no prefix nothing expires");

      --  A drag's source while the rows stand is the index taken at the
      --  press; once they moved it is found again by its path, and an item
      --  gone since ends the drag.
      Files_Suite.Support.Assert_Equal
        (P.Drag_Source_Now (2, 7, 7, "/b", Index_Of'Access), 2, "the rows unchanged: the pressed index stands");
      Files_Suite.Support.Assert_Equal
        (P.Drag_Source_Now (2, 7, 8, "/b", Index_Of'Access), 1, "the rows moved: the item is found by its path");
      Files_Suite.Support.Assert_Equal
        (P.Drag_Source_Now (2, 7, 8, "/gone", Index_Of'Access), 0, "an item gone since ends the drag");
      Files_Suite.Support.Assert_Equal
        (P.Drag_Source_Now (0, 7, 8, "/b", Index_Of'Access), 0, "no drag stays no drag");

      --  A double click is a second press on the same row of the same file
      --  within the interval.
      declare
         Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (400);
      begin
         Assert (P.Is_Double_Click (3, "/a", 3, "/a", Now + Ada.Real_Time.Milliseconds (300), Now, Interval),
                 "the same row and file within the interval is a double click");
         Assert (P.Is_Double_Click (3, "/a", 3, "/a", Now + Interval, Now, Interval),
                 "the interval's end itself still is");
         Assert (not P.Is_Double_Click (3, "/a", 3, "/a", Now + Ada.Real_Time.Milliseconds (401), Now, Interval),
                 "after the interval it is a new click");
         Assert (not P.Is_Double_Click (3, "/a", 2, "/a", Now, Now, Interval), "another row is not");
         Assert (not P.Is_Double_Click (3, "/b", 3, "/a", Now, Now, Interval),
                 "the same row showing another file (a listing reordered, a folder opened) is not");
         Assert (not P.Is_Double_Click (3, "/a", 0, "", Now, Now, Interval), "after no click it is not");
         Assert (P.Click_In_Row (0, Soon => True, Near => True) = 1 and then P.Click_In_Row (1, True, True) = 2
                 and then P.Click_In_Row (2, True, True) = 3 and then P.Click_In_Row (3, True, True) = 1
                 and then P.Click_In_Row (2, False, True) = 1 and then P.Click_In_Row (1, True, False) = 1,
                 "clicks on a preview's text count to three, soon and near one another");
      end;

      --  A press on part of a selection of several, or with Ctrl on a
      --  selected item, waits for its release; Shift extends at once.
      Assert (P.Defers_Click (True, 3, Guikit.Input.No_Modifiers), "part of a selection of several waits");
      Assert (not P.Defers_Click (True, 1, Guikit.Input.No_Modifiers), "the only selected item does not");
      Assert (not P.Defers_Click (False, 3, Guikit.Input.No_Modifiers), "an unselected item does not");
      Assert (P.Defers_Click (True, 1, [Guikit.Input.Control_Key => True, others => False]),
              "Ctrl on the only selected item waits, to toggle it on release");
      Assert (not P.Defers_Click (True, 3, [Guikit.Input.Shift_Key => True, others => False]),
              "Shift extends the range at once");

      --  A press: the second click of a double click opens, a press on part
      --  of a selection (or with Ctrl) waits, anything else acts at once.
      declare
         use type P.Press_Outcome;
         Ctrl : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
      begin
         Assert (P.Press_Kind (True, True, True, 3, Guikit.Input.No_Modifiers) = P.Press_Activates,
                 "a double click opens, even on part of a selection");
         Assert (P.Press_Kind (True, False, True, 3, Guikit.Input.No_Modifiers) = P.Press_Waits,
                 "a press on part of a selection waits for its release");
         Assert (P.Press_Kind (True, False, True, 1, Ctrl) = P.Press_Waits, "so does Ctrl on a selected item");
         Assert (P.Press_Kind (True, False, False, 3, Ctrl) = P.Press_Acts, "Ctrl on an unselected item acts");
         Assert (P.Press_Kind (False, True, True, 3, Ctrl) = P.Press_Acts, "a press on no item acts at once");
      end;

      --  A release: a drag drops on the item it ends over, never on its own
      --  source; a held-back click acts only without a drag and while its
      --  item is listed.
      declare
         use type P.Release_Outcome;
      begin
         Assert (P.Release_Of (True, 2, True, 5, False, 0) = (Drop_On => 5, Deferred_At => 0),
                 "a drag ending over another item drops on it");
         Assert (P.Release_Of (True, 2, True, 2, False, 0) = (Drop_On => 0, Deferred_At => 0),
                 "a drag ending over its own source drops nothing");
         Assert (P.Release_Of (True, 2, False, 0, False, 0) = (Drop_On => 0, Deferred_At => 0),
                 "a drag ending over no item drops nothing");
         Assert (P.Release_Of (True, 0, True, 5, False, 0) = (Drop_On => 0, Deferred_At => 0),
                 "a drag that started on no item drops nothing");
         Assert (P.Release_Of (False, 2, True, 5, False, 0) = (Drop_On => 0, Deferred_At => 0),
                 "a release without a drag drops nothing");
         Assert (P.Release_Of (False, 2, False, 0, True, 4) = (Drop_On => 0, Deferred_At => 4),
                 "a held-back click acts where its item is listed now");
         Assert (P.Release_Of (False, 2, False, 0, True, 0) = (Drop_On => 0, Deferred_At => 0),
                 "a held-back click whose item is gone acts on nothing");
         Assert (P.Release_Of (True, 2, True, 5, True, 4) = (Drop_On => 5, Deferred_At => 0),
                 "a drag spends the held-back click: the release only drops");
      end;

      --  Releasing a pressed header cell: a drag moves the column, a click
      --  sorts by a sortable one, a release outside the window does neither.
      declare
         use type P.Header_Release;
      begin
         Assert (P.Header_Release_Of (True, True, True) = P.Header_Moves_Column, "a drag moves the column");
         Assert (P.Empty_Click_Clears (Moved => False, Additive => False),
                 "a plain click on empty space clears the selection");
         Assert (not P.Empty_Click_Clears (Moved => True, Additive => False),
                 "a rectangle drag from empty space selects instead of clearing");
         Assert (not P.Empty_Click_Clears (Moved => False, Additive => True),
                 "Ctrl or Shift keeps the selection on an empty-space click");
         Assert (P.Header_Release_Of (True, True, False) = P.Header_Moves_Column, "unsortable ones too");
         Assert (P.Header_Release_Of (True, False, True) = P.Header_Sorts, "a press without a drag sorts");
         Assert (P.Header_Release_Of (True, False, False) = P.Header_Does_Nothing,
                 "a click on an unsortable column does nothing");
         Assert (P.Header_Release_Of (False, True, True) = P.Header_Does_Nothing
                 and then P.Header_Release_Of (False, False, True) = P.Header_Does_Nothing,
                 "a release outside the window neither moves nor sorts");
      end;

      --  An overlay ends a scrollbar drag of what it covers, not of its own.
      for Target in Files.Input_Actions.Scroll_Target loop
         for Top in Files.UI_Types.Input_Overlay loop
            Assert (P.Keeps_Scrollbar_Drag (Target, Top)
                    = ((Files.UI_Types."=" (Top, Files.UI_Types.Quick_Look_Overlay)
                        and then Target in Files.Input_Actions.Scroll_Quick_Look
                                         | Files.Input_Actions.Scroll_Preview_Down
                                         | Files.Input_Actions.Scroll_Preview_Across
                                         | Files.Input_Actions.Scroll_Preview_Image)
                       or else (Files.UI_Types."=" (Top, Files.UI_Types.Tree_Pick_Overlay)
                                and then Target in Files.Input_Actions.Scroll_Tree_Panel)
                       or else (Files.UI_Types."=" (Top, Files.UI_Types.Settings_Pane_Overlay)
                                and then Target in Files.Input_Actions.Scroll_Settings_Pane)
                       or else (Files.UI_Types."=" (Top, Files.UI_Types.Regexp_Helper_Overlay)
                                and then Target in Files.Input_Actions.Scroll_Regexp_Helper)
                       or else (Files.UI_Types."=" (Top, Files.UI_Types.Command_Palette_Overlay)
                                and then Target in Files.Input_Actions.Scroll_Command_Palette)),
                    "a drag of " & Files.Input_Actions.Scroll_Target'Image (Target) & " under "
                    & Files.UI_Types.Input_Overlay'Image (Top));
         end loop;
      end loop;

      --  A held key that does not repeat types on only in a text field.
      Assert (not P.Held_Key_Types (Files.UI_Types.Focus_None), "over the grid a held letter is dropped");
      for Focus in Files.UI_Types.Focus_Path_Input .. Files.UI_Types.Focus_Target'Last loop
         Assert (P.Held_Key_Types (Focus),
                 "in a text field a held letter types on: " & Files.UI_Types.Focus_Target'Image (Focus));
      end loop;
   end Test_Window_Policy;

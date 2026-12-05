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

      Assert (P.Pixel_Ratio (1600, 800, 1.0) = 2.0, "a 2x framebuffer is ratio 2");
      Assert (P.Pixel_Ratio (400, 800, 2.0) = 1.0, "never below 1");
      Assert (P.Pixel_Ratio (16_000, 800, 1.0) = 8.0, "never above 8");
      Assert (P.Pixel_Ratio (1600, 0, 1.5) = 1.5, "an unknown window size keeps the ratio in use");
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
      --  An accessibility tree waits while nobody listens, but never past
      --  the quiet interval, and never a window's first one.
      Assert
        (P.Publish_Due (First => True, Listening => False, Quiet_Passed => False), "a window's first tree registers");
      Assert (P.Publish_Due (False, True, False), "every change while an assistive technology listens");
      Assert (not P.Publish_Due (False, False, False), "a change while nobody listens waits");
      Assert (P.Publish_Due (False, False, True), "until the quiet interval has passed");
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
   end Test_Window_Policy;

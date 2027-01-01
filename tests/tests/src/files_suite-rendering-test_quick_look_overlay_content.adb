with Files.Preference_Types;
separate (Files_Suite.Rendering)
   procedure Test_Quick_Look_Overlay_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Width  : constant Natural  := 1000;
      Height : constant Natural  := 800;
      LH     : constant Positive := 20;
   begin
      --  A text preview draws its dialog panel and the previewed lines.
      declare
         Snap  : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Frame : Frame_Commands;
      begin
         Snap.Quick_Look.Open := True;
         Snap.Quick_Look.Kind := Files.Quick_Look.Text_Content;
         Snap.Quick_Look.Name := To_Unbounded_String ("readme.txt");
         Snap.Quick_Look.Text_Lines.Append (To_Unbounded_String ("first preview line"));
         Snap.Quick_Look.Text_Lines.Append (To_Unbounded_String ("second preview line"));
         Frame := Build_Frame_Commands (Snap, Width, Height, LH);
         Assert (Frame_Has_Role (Frame, Role_Dialog), "the quick look overlay emits a dialog panel node");
         Assert (Frame_Has_Text (Frame, "readme.txt"), "the quick look title shows the item name");
         Assert (Frame_Has_Text (Frame, "first preview line"), "the quick look text body shows the first line");
      end;

      --  When the compact panel cannot display every loaded line, the text
      --  scrolls: the wheel over the panel moves it as far as its last line,
      --  and only a file longer than the preview ends in the note that says so.
      declare
         Snap   : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Frame  : Frame_Commands;
         Layout : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snap, 480, 360, LH);
         Panel  : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, LH, Whole => False, Sound => False);
         Action : Files.Input_Actions.Input_Action;
         use type Files.Input_Actions.Scroll_Target;
      begin
         Snap.Quick_Look.Open := True;
         Snap.Quick_Look.Kind := Files.Quick_Look.Text_Content;
         Snap.Quick_Look.Name := To_Unbounded_String ("long.txt");
         for Line in 1 .. 30 loop
            Snap.Quick_Look.Text_Lines.Append
              (To_Unbounded_String ("preview line" & Integer'Image (Line) & "."));
         end loop;
         Frame := Build_Frame_Commands (Snap, 480, 360, LH);
         Assert (Frame_Has_Text (Frame, "preview line 1."), "the text starts at its first line");
         Assert (not Frame_Has_Text (Frame, "preview line 30."), "the last line is past the compact panel");
         Assert
           (not Frame_Has_Text (Frame, Files.Localization.Text ("quick_look.truncated")),
            "text that is all loaded is not called truncated for being taller than the panel");

         --  The wheel over the panel is the preview's, and stops at its end.
         Action := Files.Events.Translate_Scroll_At
           (Snap, Panel.X + Panel.Width / 2, Panel.Y + Panel.Height / 2, 480, 360,
            Y_Offset => -1, Line_Height => LH);
         Assert
           (Action.Kind = Files.Input_Actions.Scroll_Input_Action
            and then Action.Scroll_Area = Files.Input_Actions.Scroll_Quick_Look
            and then Action.Scroll_Lines > 0,
            "the wheel over a text preview scrolls it down");
         Snap.Quick_Look.Text_Scroll :=
           Files.Rendering.Layouts.Dialogs.Quick_Look_Max_Scroll (Snap.Quick_Look, Panel, LH);
         Assert (Snap.Quick_Look.Text_Scroll > 0, "the compact panel has text to scroll to");
         Action := Files.Events.Translate_Scroll_At
           (Snap, Panel.X + Panel.Width / 2, Panel.Y + Panel.Height / 2, 480, 360,
            Y_Offset => -1, Line_Height => LH);
         Assert (Action.Kind /= Files.Input_Actions.Scroll_Input_Action, "at its end the wheel moves nothing");

         Frame := Build_Frame_Commands (Snap, 480, 360, LH);
         Assert (Frame_Has_Text (Frame, "preview line 30."), "scrolled to its end, the last line is shown");
         Assert (not Frame_Has_Text (Frame, "preview line 1."), "and the first is not");

         --  Its bar is there to take hold of: a press on the thumb drags it
         --  from where it was taken, one above it brings its middle there.
         declare
            Bar : constant Files.Rendering.Layouts.Dialogs.Preview_Bar :=
              Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bars (Snap.Quick_Look, Panel, Layout, LH).Down;

            function Press (Y : Natural) return Files.Input_Actions.Input_Action is
              (Files.Events.Translate_Click
                 (Snap, Frame, Bar.Track_X + Bar.Thickness / 2, Y, 480, 360, Line_Height => LH));
         begin
            Assert (Bar.Visible and then Bar.Maximum = Snap.Quick_Look.Text_Scroll
                    and then Bar.Thumb_Offset + Bar.Thumb_Length = Bar.Track_Length,
                    "scrolled to its end, the thumb is at the bar's end");
            Assert (Bar.Track_X + Bar.Thickness = Panel.X + Panel.Width
                    and then Bar.Track_Y + Bar.Track_Length = Panel.Y + Panel.Height,
                    "the bar runs along the panel's right edge, down to its bottom, no margin beside it");
            Action := Press (Bar.Track_Y + Bar.Thumb_Offset + 3);
            Assert (Action.Kind = Files.Input_Actions.Scrollbar_Drag_Begin_Input_Action
                    and then Action.Scroll_Area = Files.Input_Actions.Scroll_Quick_Look
                    and then Action.Scroll_Drag_Anchor = 3,
                    "a press on a text preview's thumb begins to drag it");
            Action := Press (Bar.Track_Y);
            Assert (Action.Kind = Files.Input_Actions.Scrollbar_Drag_Begin_Input_Action
                    and then Action.Scroll_Drag_Anchor = Bar.Thumb_Length / 2,
                    "a press on the track takes the thumb by its middle");
         end;

         --  A file that goes on past what was read ends in the note.
         Snap.Quick_Look.Text_Truncated := True;
         Snap.Quick_Look.Text_Scroll :=
           Files.Rendering.Layouts.Dialogs.Quick_Look_Max_Scroll (Snap.Quick_Look, Panel, LH);
         Frame := Build_Frame_Commands (Snap, 480, 360, LH);
         Assert
           (Frame_Has_Text (Frame, Files.Localization.Text ("quick_look.truncated"))
            and then Frame_Has_Text (Frame, "preview line 30."),
            "a file longer than the preview ends in the note, after its last read line");
      end;

      --  A line wider than the panel is wrapped, not cut (Guikit.Text_Preview,
      --  whose own tests cover the rows): its end is drawn, on a later row.
      declare
         Snap  : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Frame : Frame_Commands;
      begin
         Snap.Quick_Look.Open := True;
         Snap.Quick_Look.Kind := Files.Quick_Look.Text_Content;
         Snap.Quick_Look.Name := To_Unbounded_String ("wide.txt");
         Snap.Quick_Look.Text_Lines.Append
           (To_Unbounded_String (String'(1 .. 200 => 'x') & " end-of-the-line"));
         Frame := Build_Frame_Commands (Snap, 480, 360, LH);
         Assert (Frame_Has_Text (Frame, "end-of-the-line"), "a wide line's end is drawn, wrapped");
      end;

      --  Source is coloured by what its name says it is: a keyword, a comment
      --  and a number each in their colour, at the cell they start in. The
      --  same words in a text file are plain.
      declare
         Snap   : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Layout : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH);
         Panel  : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, LH, Whole => False, Sound => False);
         Frame  : Frame_Commands;
         --  Beside the numbers of its two lines.
         Text_X : constant Natural := Panel.Content_X + 2 * Guikit.Layout.Caret_Advance_Width (LH);

         --  Whether Text is drawn, alone, in Color (at X when X is given).
         function Drawn (Text : String; Color : Guikit.Draw.Render_Color; X : Integer := -1) return Boolean is
           (for some Command of Frame.Overlay_Text =>
              To_String (Command.Text) = Text and then Command.Color = Color
              and then (X < 0 or else Command.X = X));
      begin
         Snap.Quick_Look.Open := True;
         Snap.Quick_Look.Kind := Files.Quick_Look.Text_Content;
         Snap.Quick_Look.Name := To_Unbounded_String ("main.adb");
         Snap.Quick_Look.Text_Lines.Append (To_Unbounded_String ("procedure Main is  -- start"));
         Snap.Quick_Look.Text_Lines.Append (To_Unbounded_String ("   X : Integer := 42;"));
         Frame := Build_Frame_Commands (Snap, Width, Height, LH);
         Assert (Drawn ("procedure", Guikit.Draw.Syntax_Keyword_Color, Text_X), "a keyword is in its colour");
         Assert
           (Drawn ("is", Guikit.Draw.Syntax_Keyword_Color,
                   Text_X + 15 * Guikit.Layout.Caret_Advance_Width (LH)),
            "a later keyword starts at its cell");
         Assert (Drawn ("-- start", Guikit.Draw.Syntax_Comment_Color), "a comment is muted");
         Assert (Drawn ("42", Guikit.Draw.Syntax_Number_Color), "a number is in its colour");
         Assert (Drawn (" Main ", Guikit.Draw.Syntax_Text_Color), "the rest is in the text colour");

         Snap.Quick_Look.Name := To_Unbounded_String ("notes.txt");
         Frame := Build_Frame_Commands (Snap, Width, Height, LH);
         Assert (Drawn ("procedure Main is  -- start", Guikit.Draw.Syntax_Text_Color),
                 "a text file's line is plain, whole");
      end;

      --  When closed the overlay draws nothing.
      declare
         Snap  : constant View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Frame : constant Frame_Commands := Build_Frame_Commands (Snap, Width, Height, LH);
      begin
         Assert (not Frame_Has_Text (Frame, "readme.txt"), "no quick look content is drawn when closed");
      end;
   end Test_Quick_Look_Overlay_Content;

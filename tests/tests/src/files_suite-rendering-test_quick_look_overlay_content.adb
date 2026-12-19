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
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, LH);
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

      --  A line wider than the panel is wrapped, not cut: its rows each fit,
      --  break after a space where there is one, and joined are the line.
      declare
         Snap    : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Layout  : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snap, 480, 360, LH);
         Panel   : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, LH);
         Columns : constant Natural :=
           Files.Rendering.Layouts.Dialogs.Quick_Look_Text_Width (Panel, LH)
           / Guikit.Layout.Caret_Advance_Width (LH);
         Long    : Unbounded_String;
         Joined  : Unbounded_String;
         Rows    : Files.Types.String_Vectors.Vector;
         Frame   : Frame_Commands;
      begin
         for Word in 1 .. 40 loop
            Append (Long, "word" & Integer'Image (Word) & " ");
         end loop;
         Append (Long, String'(1 .. 300 => 'x') & " end-of-the-line");
         Snap.Quick_Look.Open := True;
         Snap.Quick_Look.Kind := Files.Quick_Look.Text_Content;
         Snap.Quick_Look.Name := To_Unbounded_String ("wide.txt");
         Snap.Quick_Look.Text_Lines.Append (Long);
         Snap.Quick_Look.Text_Lines.Append (Null_Unbounded_String);
         Rows := Files.Rendering.Layouts.Dialogs.Quick_Look_Wrapped_Rows (Snap.Quick_Look, Panel, LH);
         Assert (Natural (Rows.Length) > 3, "a wide line takes several rows:" & Rows.Length'Image);
         for Index in Rows.First_Index .. Rows.Last_Index - 1 loop
            Assert
              (Guikit.Utf8.Display_Units (To_String (Rows (Index))) <= Columns,
               "row" & Index'Image & " fits the panel");
            Append (Joined, Rows (Index));
         end loop;
         Assert (Joined = Long, "the rows, joined, are the line");
         Assert (Element (Rows (Rows.First_Index), Length (Rows (Rows.First_Index))) = ' ',
                 "a row of words ends after a space");
         Assert (Length (Rows.Last_Element) = 0, "an empty line stays a row");
         Snap.Quick_Look.Text_Scroll :=
           Files.Rendering.Layouts.Dialogs.Quick_Look_Max_Scroll (Snap.Quick_Look, Panel, LH);
         Frame := Build_Frame_Commands (Snap, 480, 360, LH);
         Assert (Frame_Has_Text (Frame, To_String (Rows (Rows.Last_Index - 1))),
                 "scrolled to the end, the line's last row is drawn");
      end;

      --  When closed the overlay draws nothing.
      declare
         Snap  : constant View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Frame : constant Frame_Commands := Build_Frame_Commands (Snap, Width, Height, LH);
      begin
         Assert (not Frame_Has_Text (Frame, "readme.txt"), "no quick look content is drawn when closed");
      end;
   end Test_Quick_Look_Overlay_Content;

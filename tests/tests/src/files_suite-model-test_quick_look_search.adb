with Files.Controller.Testing;
with Files.Events;
with Files.Input_Actions;
with Files.Interaction;
with Files.Model.Quick_Look;
with Files.Quick_Look;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Testing;
with Files.Types;
with Files.UI_Types;
with Guikit.Draw;
with Guikit.Layout;

separate (Files_Suite.Model)
   procedure Test_Quick_Look_Search (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package QL renames Files.Model.Quick_Look;
      use type Files.Input_Actions.Input_Action_Kind;
      use type Files.UI_Types.Focus_Target;
      use type Guikit.Draw.Render_Color;

      LH       : constant Positive := 20;
      Width    : constant Natural := 900;
      Height   : constant Natural := 300;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Own      : Files.Model.Window_Model;

      function Text_Of (Count : Positive) return Files.Quick_Look.Quick_Look_Content is
      begin
         return Content : Files.Quick_Look.Quick_Look_Content do
            Content.Kind := Files.Quick_Look.Text_Content;
            Content.Name := To_Unbounded_String ("notes.txt");
            for Line in 1 .. Count loop
               Content.Text_Lines.Append
                 (To_Unbounded_String (if Line mod 20 = 0 then "a Needle here" else "hay"));
            end loop;
         end return;
      end Text_Of;

      procedure Press (Key : Guikit.Input.Key_Code; Held : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) is
         Result : Files.Interaction.Interaction_Result;
      begin
         Files.Interaction.Handle_Key (Own, Settings, "", Key, Held, Result);
      end Press;

      procedure Type_Text (Text : String) is
         Result : Files.Interaction.Interaction_Result;
      begin
         Files.Interaction.Append_Text (Own, Settings, "", Text, Result);
      end Type_Text;

      Control : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
      Shift   : constant Guikit.Input.Modifier_Set := [Guikit.Input.Shift_Key => True, others => False];

      --  What the window does before a frame (Fit_Preview).
      procedure Reveal is
         Snap   : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Layout : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH);
         Panel  : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, LH, Whole => Snap.Preview_Window);
      begin
         Files.Controller.Reveal_Preview_Match
           (Own,
            Row        => Files.Rendering.Layouts.Dialogs.Current_Match_Row (Snap.Quick_Look, Panel, LH),
            Page_Rows  => Files.Rendering.Layouts.Dialogs.Quick_Look_Text_Rows (Snap.Quick_Look, Panel, LH),
            Max_Scroll => Files.Rendering.Layouts.Dialogs.Quick_Look_Max_Scroll (Snap.Quick_Look, Panel, LH));
      end Reveal;
   begin
      QL.Open (Source, Text_Of (100));
      Files.Controller.Open_Preview_Window (Source, Own, Settings);
      Assert (QL.Is_Searchable (Own) and then not QL.Search_Is_Active (Own), "a text preview can be searched");

      --  Ctrl+F, then typed: every place, the first one shown.
      Press (Guikit.Input.Key_F, Control);
      Assert (Files.Model.Focus (Own) = Files.UI_Types.Focus_Preview_Search, "Ctrl+F goes to the search field");
      Type_Text ("nee");
      Type_Text ("dle");
      Files_Suite.Support.Assert_Equal (QL.Search_Text (Own), "needle", "what is typed is searched for");
      Files_Suite.Support.Assert_Equal (Natural (QL.Matches (Own).Length), 5, "and found whatever its case");
      Files_Suite.Support.Assert_Equal (QL.Current_Match (Own), 1, "from the first");
      Assert (QL.Match_Is_Unrevealed (Own), "the window is to scroll to it");
      Reveal;
      Assert (not QL.Match_Is_Unrevealed (Own) and then QL.Scroll_Lines (Own) in 8 .. 19,
              "and does, so the 20th line is in the panel");

      --  Return and F3 go on, Shift back, round the ends.
      Press (Guikit.Input.Key_Return);
      Files_Suite.Support.Assert_Equal (QL.Current_Match (Own), 2, "Return shows the next match");
      Press (Guikit.Input.Key_F3);
      Files_Suite.Support.Assert_Equal (QL.Current_Match (Own), 3, "F3 the one after");
      Press (Guikit.Input.Key_Return, Shift);
      Press (Guikit.Input.Key_F3, Shift);
      Press (Guikit.Input.Key_F3, Shift);
      Files_Suite.Support.Assert_Equal (QL.Current_Match (Own), 5, "Shift goes back, past the first to the last");
      Press (Guikit.Input.Key_F3);
      Files_Suite.Support.Assert_Equal (QL.Current_Match (Own), 1, "and past the last comes the first");

      --  An edit goes on from the match shown; a space is typed, not a close.
      Press (Guikit.Input.Key_F3);
      Press (Guikit.Input.Key_Space);
      Type_Text (" ");
      Assert (QL.Is_Open (Own) and then QL.Search_Text (Own) = "needle ", "Space is typed into the field");
      Files_Suite.Support.Assert_Equal (QL.Current_Match (Own), 2, "a longer search stays where it is");
      Press (Guikit.Input.Key_Backspace);
      Files_Suite.Support.Assert_Equal (QL.Search_Text (Own), "needle", "Backspace deletes in the field");
      Type_Text ("x");
      Assert (QL.Matches (Own).Is_Empty and then QL.Current_Match (Own) = 0, "nothing found is no match");
      declare
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Files.Rendering.Testing.Build_Snapshot (Own), Width, Height, LH);
      begin
         for Piece of Files.Types.String_Vectors.Vector'
                        [To_Unbounded_String ("needlex"), To_Unbounded_String ("0/0")]
         loop
            Assert ((for some Item of Frame.Text =>
                       Item.Text = Piece and then Item.Color = Guikit.Draw.Error_Text_Color),
                    "and is red: " & To_String (Piece));
         end loop;
      end;
      Press (Guikit.Input.Key_Backspace);

      Reveal;

      --  Drawn: the field where a window's filter is, the count, the matches.
      declare
         Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH);
         Field : constant Files.Rendering.Layouts.Field_Text_Region :=
           Files.Rendering.Layouts.Dialogs.Preview_Search_Region (Width, LH);
         Box_Y : constant Natural := Files.Rendering.Layouts.Toolbar_Box_Y (0, LH);
         Box_H : constant Natural := Guikit.Layout.Toolbar_Input_Height (LH);
         Click : constant Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Click
             (Snapshot => Snap, Frame => Frame, X => Field.X + 1, Y => Box_Y + Box_H / 2,
              Width => Width, Height => Height, Line_Height => LH);
         Asked : constant Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Field_Request (Field.Field_X, Box_Y, Field.Field_Width, Box_H, Width, 0, LH);
      begin
         Assert
           (Field.Field_X = Guikit.Layout.Filter_Input_Field_X (Guikit.Layout.Calculate_Toolbar_Layout (Width, LH))
            and then Field.Field_X + Field.Field_Width <= Width,
            "the search field begins where a window's filter does");
         Assert ((for some Item of Frame.Text => Item.Text = To_Unbounded_String ("2/5")),
                 "the count says which match of how many");
         Assert ((for some Rect of Frame.Overlay_Rectangles => Rect.Color = Guikit.Draw.Accent_Orange_Color),
                 "the match shown is outlined");
         Assert (Click.Kind = Files.Input_Actions.Text_Click_Input_Action
                 and then Click.Focus_Target = Files.UI_Types.Focus_Preview_Search
                 and then Click.Cursor_Position = 0,
                 "a click in the field puts the caret there");
         Assert (Asked.Kind = Files.Input_Actions.Command_Input_Action
                 and then Asked.Command = Files.Commands.Focus_Filter_Input_Command,
                 "a screen reader's request on it focuses it");
      end;

      --  The next file is searched too; an image has no field.
      QL.Open (Own, Text_Of (40));
      Files_Suite.Support.Assert_Equal (Natural (QL.Matches (Own).Length), 2, "the search goes on in the next file");
      Assert (Files.Model.Focus (Own) = Files.UI_Types.Focus_Preview_Search, "with the keyboard still in the field");
      declare
         Image : Files.Quick_Look.Quick_Look_Content;
      begin
         Image.Kind := Files.Quick_Look.Image_Content;
         QL.Open (Own, Image);
      end;
      Assert (not QL.Is_Searchable (Own) and then Files.Model.Focus (Own) = Files.UI_Types.Focus_None
              and then QL.Matches (Own).Is_Empty, "an image is not searched");
      Press (Guikit.Input.Key_F, Control);
      Assert (Files.Model.Focus (Own) = Files.UI_Types.Focus_None, "nor does Ctrl+F do anything over one");
      QL.Open (Own, Text_Of (40));

      --  Escape ends the search, then closes the preview.
      Press (Guikit.Input.Key_Escape);
      Assert (QL.Is_Open (Own) and then QL.Search_Text (Own) = "" and then QL.Matches (Own).Is_Empty
              and then Files.Model.Focus (Own) = Files.UI_Types.Focus_None, "Escape ends the search first");
      Press (Guikit.Input.Key_Escape);
      Assert (not QL.Is_Open (Own), "and then closes the preview");
   end Test_Quick_Look_Search;

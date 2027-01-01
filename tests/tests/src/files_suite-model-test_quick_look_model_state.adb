with Guikit.Layout;
with Files_Suite.Support;
with Guikit.Input;
with Files.Controller.Testing;
with Files.Input_Actions;
with Files.Rendering.Testing;
with Files.Model.Quick_Look;
with Guikit.Shared_Bytes;
with Interfaces;
with Files.Controller;
with Files.Events;
with Files.Rendering.Display_Text;
with Files.Rendering.Layouts.Dialogs;
with Files.Settings;
with Files_Suite.Support.Models;
with Guikit.Mirroring;
separate (Files_Suite.Model)
   procedure Test_Quick_Look_Model_State (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Quick_Look.Content_Kind;
      Model : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
   begin
      Files_Suite.Support.Models.Select_Name (Model, "Alpha.txt");
      Assert (not Files.Model.Quick_Look.Is_Open (Model), "quick look starts closed");

      Files.Model.Quick_Look.Toggle (Model);
      Assert (Files.Model.Quick_Look.Is_Open (Model), "toggling with a single selection opens quick look");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Quick_Look.Path (Model),
         To_String (Files.Model.Selection.Selected_Item (Model).Full_Path),
         "quick look records the previewed item path");
      Assert
        (Files.Model.Quick_Look.Content_Of (Model).Kind = Files.Quick_Look.Info_Content,
         "the pure toggle prepares metadata-only info content");

      declare
         Content  : constant Files.Quick_Look.Quick_Look_Content :=
           (Kind         => Files.Quick_Look.Image_Content,
            Image_Width  => Natural'Last,
            Image_Height => Natural'Last,
            others       => <>);
         Snapshot : Files.Rendering.View_Snapshot;
      begin
         Files.Model.Quick_Look.Open (Model, Content);
         Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
         Assert
           (Snapshot.Quick_Look.Image_Width = 0
              and then Snapshot.Quick_Look.Image_Height = 0,
            "impossible quick-look dimensions are rejected without arithmetic overflow");
      end;

      Files.Model.Quick_Look.Toggle (Model);
      Assert (not Files.Model.Quick_Look.Is_Open (Model), "toggling again closes quick look");

      --  Reopen, then a selection change closes the now-stale preview.
      Files.Model.Quick_Look.Toggle (Model);
      Assert (Files.Model.Quick_Look.Is_Open (Model), "quick look reopens for the current selection");
      Files_Suite.Support.Models.Select_Name (Model, "Beta.txt");
      Assert (not Files.Model.Quick_Look.Is_Open (Model), "changing the selection closes quick look");

      --  The preview moves to a window of its own: the browser's closes,
      --  the window shows the same item over the same listing, all panel.
      Files.Model.Quick_Look.Toggle (Model);
      --  A dragged thumb places a text, by the rows it wraps to: one long
      --  line has more of them than lines.
      declare
         Text_Model : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Content    : Files.Quick_Look.Quick_Look_Content;
      begin
         Content.Kind := Files.Quick_Look.Text_Content;
         Content.Text_Lines.Append (To_Unbounded_String (String'(1 .. 900 => 'x')));
         Files.Model.Quick_Look.Open (Text_Model, Content);
         Files.Controller.Scroll_To (Text_Model, Files.Input_Actions.Scroll_Quick_Look, 7);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Quick_Look.Scroll_Lines (Text_Model), 7, "a dragged thumb scrolls a text to where it is put");
         Files.Controller.Scroll_To (Text_Model, Files.Input_Actions.Scroll_Quick_Look, 2);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Quick_Look.Scroll_Lines (Text_Model), 2, "and back up");
      end;

      declare
         Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Own      : Files.Model.Window_Model;
         Snapshot : Files.Rendering.View_Snapshot;
         Layout   : Files.Rendering.Layout_Metrics;
         Panel    : Files.Rendering.Layouts.Dialogs.Quick_Look_Layout;
      begin
         Files.Controller.Open_Preview_Window (Model, Own, Settings);
         --  F11 makes the window full screen over the preview, and Escape
         --  leaves full screen before it closes the preview.
         Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Own, Settings, Guikit.Input.Key_F11));
         Assert (Files.Model.Full_Screen (Own) and then Files.Model.Quick_Look.Is_Open (Own),
                 "F11 over a preview makes its window full screen");
         Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Own, Settings, Guikit.Input.Key_Escape));
         Assert (not Files.Model.Full_Screen (Own) and then Files.Model.Quick_Look.Is_Open (Own),
                 "Escape leaves full screen first, the preview still open");
         Assert (not Files.Model.Quick_Look.Is_Open (Model), "the browser window's preview closes");
         Assert (not Files.Model.Quick_Look.Is_Window (Model), "and it stays a browser window");
         Assert (Files.Model.Quick_Look.Is_Window (Own) and then Files.Model.Quick_Look.Is_Open (Own),
                 "the preview's window shows the preview");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Selection.Selected_Name (Own), "Beta.txt", "with the previewed item selected");
         Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Assert (Snapshot.Preview_Window, "the snapshot says whose window it is");
         Layout := Files.Rendering.Layouts.Calculate_Layout (Snapshot, 900, 600, 20);
         Panel := Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout (Layout, 20,
           Whole => True, Sound => False);
         Assert (Layout.Toolbar_Height > 0
                 and then Layout.Bottom_Bar_Height = Files.Rendering.Layouts.Bottom_Bar_Height (20)
                 and then Panel.X = 0 and then Panel.Y = 0
                 and then Panel.Width = 900 and then Panel.Height = 600 - Layout.Bottom_Bar_Height,
                 "its panel is the window down to a bottom bar as tall as every window's");
         Assert (not Panel.Close_Button.Visible and then Panel.Title_W = 0,
                 "which titles and closes it: the panel has no title or close button");
         declare
            use Files.Rendering.Layouts.Dialogs;
            Main : constant Guikit.Layout.Toolbar_Layout := Guikit.Layout.Calculate_Toolbar_Layout (900, 20);
         begin
            Assert (Panel.Toolbar_Y = 0 and then Panel.Toolbar_Height = Files.Rendering.Layouts.Toolbar_Height (20)
                    and then Panel.Body_Y = Panel.Toolbar_Height,
                    "the preview's toolbar is as tall as a browser window's, at the window's top");
            for Button in Open_Button .. Full_Size_Button loop
               Assert
                 (Panel.Buttons (Button) =
                    (X      => Guikit.Layout.Toolbar_Left_Button_X (Main, Preview_Button'Pos (Button)),
                     Y      => Files.Rendering.Layouts.Toolbar_Box_Y (0, 20),
                     Width  => Guikit.Layout.Toolbar_Left_Button_Width (Main, Preview_Button'Pos (Button)),
                     Height => Guikit.Layout.Toolbar_Input_Height (20)),
                  "its buttons stand where that toolbar's do");
            end loop;
         end;
         --  Zoom: the window's text follows it; an image past 100 is shown
         --  by its middle part, which the pan moves within the image.
         Files.Controller.Zoom_Preview (Own, 2);
         Assert (Files.Model.Quick_Look.Zoom (Own) = 150, "two steps in from 100 is 150");
         Assert (Files.Model.Quick_Look.Text_Zoom (Own) = 100, "an item shown by its details has nothing to zoom");
         Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Assert (Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bottom_Bar
                   (Snapshot.Quick_Look, 900, 20).Slider.Width = 0,
                 "so its bottom bar has no slider");
         declare
            use type Files.Input_Actions.Input_Action_Kind;
            Text_Source, Text_Own : Files.Model.Window_Model;
            Content : Files.Quick_Look.Quick_Look_Content;
            Bar     : Files.Rendering.Layouts.Dialogs.Preview_Bottom_Bar;
            Frame   : Files.Rendering.Frame_Commands;

            function Pressed (X : Natural) return Files.Input_Actions.Input_Action_Kind is
              (Files.Events.Translate_Click
                 (Snapshot => Snapshot, Frame => Frame, X => X, Y => 595,
                  Width => 900, Height => 600, Line_Height => 20).Kind);

            --  How many of the overlay's texts are marked as zoomed.
            function Zoomed_Count return Natural is
              ([for Command of Frame.Overlay_Text => (if Command.Zoomed then 1 else 0)]'Reduce ("+", 0));
         begin
            Text_Source := Files_Suite.Support.Models.Sample_Model;
            Content.Kind := Files.Quick_Look.Text_Content;
            Content.Text_Lines.Append (To_Unbounded_String ("some text"));
            Content.Size := 2048;
            Content.Filetype := To_Unbounded_String ("text/x-log");
            Content.Text_Truncated := True;
            Content.Size_Available := True;
            Files.Model.Quick_Look.Open (Text_Source, Content);
            Files.Controller.Open_Preview_Window (Text_Source, Text_Own, Settings);
            Files.Controller.Set_Preview_Zoom (Text_Own, 150);
            Assert (Files.Model.Quick_Look.Text_Zoom (Text_Own) = 150, "a text is drawn at the zoom");
            Snapshot := Files.Rendering.Testing.Build_Snapshot (Text_Own);
            Assert (Files.Rendering.Preview_Line_Height (Snapshot.Quick_Look, 20) = 30, "its rows are taller by it");
            Bar := Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bottom_Bar (Snapshot.Quick_Look, 900, 20);
            Assert (Bar.Slider.Width = Files.Rendering.Layouts.Zoom_Slider_Width (20)
                    and then Bar.Size_X + Bar.Size_Width <= Bar.Slider.X
                    and then Bar.Zoom_X + Bar.Zoom_Width <= 900,
                    "the size, the slider and the zoom lie side by side");
            Assert (Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bottom_Bar
                      (Snapshot.Quick_Look, 200, 20).Slider.Width = 0,
                    "a bar too narrow for it leaves the slider out");
            Frame := Files.Rendering.Build_Frame_Commands (Snapshot, 900, 600, 20);
            Assert (Frame.Text_Zoom = 150 and then Zoomed_Count = 3,
                    "only the file's text, its line's number and the note that it goes on are marked for the zoom");
            Assert ((for some Command of Frame.Text =>
                       To_String (Command.Text) = Files.Rendering.Display_Text.Size_Text (2048)),
                    "the bar says the file's size");
            Assert ((for some Command of Frame.Text => To_String (Command.Text) = "150 %"), "and the zoom");
            Assert ((for some Command of Frame.Text => To_String (Command.Text) = "text/x-log"), "and its filetype");
            Assert (Files.Model.Quick_Look.Wants_Line_Count (Text_Own)
                    and then Length (Snapshot.Quick_Look.Extent) = 0,
                    "a text read in part has its lines counted in the file");
            Files.Model.Quick_Look.Set_Line_Count (Text_Own, "/elsewhere", 7, Capped => False);
            Assert (Files.Model.Quick_Look.Wants_Line_Count (Text_Own), "another file's count is not its own");
            Files.Model.Quick_Look.Set_Line_Count (Text_Own, "", 1, Capped => False);
            Assert (not Files.Model.Quick_Look.Wants_Line_Count (Text_Own), "counted once");
            Snapshot := Files.Rendering.Testing.Build_Snapshot (Text_Own);
            Files_Suite.Support.Assert_Equal
              (To_String (Snapshot.Quick_Look.Extent),
               "1 " & Files.Localization.Text ("quick_look.line"), "and said beside the size");
            Bar := Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bottom_Bar (Snapshot.Quick_Look, 900, 20);
            Assert (Bar.Size_X + Bar.Size_Width < Bar.Extent_X
                    and then Bar.Extent_X + Bar.Extent_Width < Bar.Filetype_X
                    and then Bar.Filetype_Width > 0
                    and then Bar.Filetype_X + Bar.Filetype_Width <= Bar.Slider.X,
                    "size, lines and filetype stand in a row before the slider");
            --  A tooltip over the text: the text stays whole beneath it, and
            --  the tooltip's own is above the level that ends with it.
            Frame := Files.Rendering.Build_Frame_Commands (Snapshot, 900, 600, 20);
            declare
               Tipped : constant Files.Rendering.Frame_Commands :=
                 Files.Rendering.Build_Frame_Commands
                   (Snapshot, 900, 600, 20,
                    Pointer => (Hover_X => 10, Hover_Y => 10, Has_Hover => True, others => <>));
            begin
               Assert (Tipped.Overlay_Text.Last_Index = Frame.Overlay_Text.Last_Index + 1
                       and then Tipped.Overlay_Levels.Last_Element.Glyphs = Frame.Overlay_Text.Last_Index,
                       "a tooltip takes no text out from under it");
            end;
            Assert (Pressed (Bar.Slider.X + 5) = Files.Input_Actions.Zoom_Slider_Begin_Input_Action,
                    "a press on the slider begins its drag");
            Assert (Pressed (Bar.Size_X) = Files.Input_Actions.No_Input_Action, "one beside it does nothing");
            Files.Controller.Set_Preview_Zoom (Text_Own, 110);
            Files.Controller.Zoom_Preview (Text_Own, -1);
            Assert (Files.Model.Quick_Look.Zoom (Text_Own) = 100, "a step out from between two levels is the lower");
            Files.Controller.Set_Preview_Zoom (Text_Own, 5000);
            Assert (Files.Model.Quick_Look.Zoom (Text_Own) = Files.Quick_Look.Most_Zoom, "the zoom keeps its limits");
         end;
         Files.Controller.Zoom_Preview (Model, 2);
         Assert (Files.Model.Quick_Look.Text_Zoom (Model) = 100, "a browser window's text is not");
         Files.Controller.Zoom_Preview (Own, Integer'First);
         Assert (Files.Model.Quick_Look.Zoom (Own) = 100, "the reset returns to 100");
         declare
            Pixels : Guikit.Shared_Bytes.Byte_Vectors.Vector;
            Image  : Files.Quick_Look.Quick_Look_Content;
         begin
            for Index in 0 .. 8 * 8 * 4 - 1 loop
               Pixels.Append (Interfaces.Unsigned_8 (Index mod 256));
            end loop;
            Image.Kind := Files.Quick_Look.Image_Content;
            Image.Image_Width := 8;
            Image.Image_Height := 8;
            Image.Image_Pixels := Guikit.Shared_Bytes.To_Shared (Pixels);
            Files.Controller.Set_Preview_Box (Own, Width => 8, Height => 4);
            Files.Model.Quick_Look.Open (Own, Image);
            Assert (not Files.Model.Quick_Look.Zoomed_In (Own), "an image at 100 is shown whole");
            Files.Controller.Zoom_Preview (Own, 3);
            Assert (Files.Model.Quick_Look.Zoom (Own) = 200 and then Files.Model.Quick_Look.Zoomed_In (Own),
                    "three steps in is 200, shown by a part");
            Assert (Files.Model.Quick_Look.Text_Zoom (Own) = 100, "an image's zoom leaves the text size alone");
            Assert (Files.Model.Quick_Look.View_Width (Own) = 8 and then Files.Model.Quick_Look.View_Height (Own) = 4
                    and then Guikit.Shared_Bytes.Length (Files.Model.Quick_Look.View_Pixels (Own)) = 8 * 4 * 4,
                    "the part fills the box, wider than the fitted image was");
            Assert (Natural (Guikit.Shared_Bytes.Element (Files.Model.Quick_Look.View_Pixels (Own), 1)) = 2 * 8 * 4,
                    "cut from the middle");
            Files.Controller.Pan_Preview (Own, Right => 64, Down => 64);
            Assert (Natural (Guikit.Shared_Bytes.Element (Files.Model.Quick_Look.View_Pixels (Own), 1))
                    = 4 * 8 * 4,
                    "a pan stops at the image's edge");
            Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
            Assert (Snapshot.Quick_Look.Image_Width = 8 and then Snapshot.Quick_Look.Zoom = 200,
                    "the snapshot carries the part shown");
            --  With the pointer, what is under it stays there.
            declare
               procedure Zoom_From (Row, Scrolled : Natural; Message : String) is
               begin
                  Files.Controller.Zoom_Preview (Own, Integer'First);
                  Files.Controller.Zoom_Preview (Own, 3, Held => True, At_X => 4, At_Y => Row);
                  Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Scroll_Y (Own), Scrolled, Message);
               end Zoom_From;
            begin
               Zoom_From (0, 0, "from the top edge it stays at the top");
               Zoom_From (1, 1, "a row down, that row stays");
               Zoom_From (4, 4, "from the bottom edge it stays at the bottom");
            end;
            --  A press on it takes hold of it, to drag it about.
            Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
            declare
               use type Files.Input_Actions.Scroll_Target;
               Pressed : constant Files.Input_Actions.Input_Action :=
                 Files.Events.Translate_Click
                   (Snapshot => Snapshot, Frame => Files.Rendering.Build_Frame_Commands (Snapshot, 900, 700, 20),
                    X => 450, Y => 350, Width => 900, Height => 700, Line_Height => 20);
            begin
               Assert (Files.Input_Actions."="
                         (Pressed.Kind, Files.Input_Actions.Scrollbar_Drag_Begin_Input_Action)
                       and then Pressed.Scroll_Area = Files.Input_Actions.Scroll_Preview_Image,
                       "a press on an image larger than its box begins a drag of it");
            end;
            --  Full size: the image at its own size, cut to the box.
            declare
               Full : Guikit.Shared_Bytes.Byte_Vectors.Vector;
               function First_Shown return Natural is
                 (Natural (Guikit.Shared_Bytes.Element (Files.Model.Quick_Look.View_Pixels (Own), 1)));
            begin
               for P in 0 .. 16 * 16 - 1 loop
                  Full.Append (Interfaces.Unsigned_8 (P mod 256));
                  Full.Append (0);
                  Full.Append (0);
                  Full.Append (255);
               end loop;
               Files.Model.Quick_Look.Toggle_Full_Size (Own);
               Assert (Files.Model.Quick_Look.Full_Size (Own) and then Files.Model.Quick_Look.Wanted_Image (Own).Wanted,
                       "full size asks for the image at its own size");
               Files.Controller.Set_Preview_Box (Own, Width => 3, Height => 2);
               Files.Model.Quick_Look.Set_Full_Image (Own, "", Guikit.Shared_Bytes.To_Shared (Full), 16, 16);
               Assert (Files.Model.Quick_Look.Full_Width (Own) = 16
                       and then not Files.Model.Quick_Look.Wanted_Image (Own).Wanted,
                       "once here it is shown");
               Assert (Files.Model.Quick_Look.View_Width (Own) = 3
                       and then Files.Model.Quick_Look.View_Height (Own) = 2,
                       "as much of it as the box holds");
               Assert (First_Shown = 7 * 16 + 6, "from its middle");
               Files.Controller.Pan_Preview (Own, Right => 64, Down => 64);
               Assert (First_Shown = (14 * 16 + 13) mod 256, "scrolled no further than its edge");
               Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
               Assert (Snapshot.Quick_Look.Full_Size and then Snapshot.Quick_Look.Full_Width = 16
                       and then Snapshot.Quick_Look.Image_Width = 3 and then Snapshot.Quick_Look.Scroll_X = 13
                       and then Snapshot.Quick_Look.Scroll_Y = 14,
                       "the snapshot carries the part shown and where it is");
               --  The slider snaps to full size close to it, from either side,
               --  and leaves it further off; the keys' steps do not snap. The
               --  16-pixel image fitted into 32 x 20 is 20 high: its own size
               --  is 80 %.
               declare
                  Slid : Files.Model.Window_Model := Own;
               begin
                  Files.Model.Quick_Look.Set_Image
                    (Slid, "", Guikit.Shared_Bytes.To_Shared (Full), 16, 16,
                     Source_Width => 16, Source_Height => 16);
                  Assert (To_String (Files.Rendering.Testing.Build_Snapshot (Slid).Quick_Look.Extent)
                          = "16 " & Character'Val (16#C3#) & Character'Val (16#97#) & " 16",
                          "the bar says how large the image is");
                  Files.Controller.Set_Preview_Box (Slid, Width => 32, Height => 20);
                  Files_Suite.Support.Assert_Equal
                    (Files.Model.Quick_Look.Shown_Zoom (Slid), 80, "the slider stands at the own size's zoom");
                  Files.Controller.Set_Preview_Zoom (Slid, 100);
                  Assert (not Files.Model.Quick_Look.Full_Size (Slid)
                          and then Files.Model.Quick_Look.Shown_Zoom (Slid) = 100,
                          "dragged away it leaves full size");
                  for Percent in 72 .. 88 loop
                     Files.Controller.Set_Preview_Zoom (Slid, 50);
                     Assert (not Files.Model.Quick_Look.Full_Size (Slid), "50 % is no snap");
                     Files.Controller.Set_Preview_Zoom (Slid, Percent);
                     Assert (Files.Model.Quick_Look.Full_Size (Slid), "close to it, it snaps:" & Percent'Image);
                  end loop;
                  Files.Model.Quick_Look.Set_Full_Image (Slid, "", Guikit.Shared_Bytes.To_Shared (Full), 16, 16);
                  Files.Controller.Zoom_Preview (Slid, 1);
                  Assert (not Files.Model.Quick_Look.Full_Size (Slid), "a key's step leaves it");
                  Files_Suite.Support.Assert_Equal
                    (Files.Model.Quick_Look.Zoom (Slid), 100, "for the level above the size seen, not the one before");

                  --  An image larger than the box: a step in from its own
                  --  size never makes it smaller, one out never larger.
                  Files.Controller.Set_Preview_Box (Slid, Width => 4, Height => 4);
                  Files.Controller.Set_Preview_Zoom (Slid, 400);
                  Assert (Files.Model.Quick_Look.Full_Size (Slid), "its own size is four times the box");
                  Files.Controller.Zoom_Preview (Slid, 1);
                  Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Zoom (Slid), 600, "a step in is larger");
                  Files.Controller.Set_Preview_Zoom (Slid, 400);
                  Files.Controller.Zoom_Preview (Slid, -1);
                  Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Zoom (Slid), 300, "a step out smaller");
                  Files.Controller.Set_Preview_Box (Slid, Width => 1, Height => 1);
                  Files.Model.Quick_Look.Toggle_Full_Size (Slid);
                  Files.Controller.Zoom_Preview (Slid, 1);
                  Assert (Files.Model.Quick_Look.Full_Size (Slid), "shown past the largest zoom, a step in leaves it");
                  Files.Controller.Zoom_Preview (Slid, -1);
                  Files_Suite.Support.Assert_Equal (Files.Model.Quick_Look.Zoom (Slid), 800, "a step out is that zoom");

                  --  Zoomed out and in again, it is the place under the
                  --  pointer that grows, not where it was once scrolled.
                  Files.Controller.Set_Preview_Box (Slid, Width => 4, Height => 4);
                  Files.Controller.Set_Preview_Zoom (Slid, 600);
                  Files.Controller.Pan_Preview (Slid, Right => 64, Down => 64);
                  Assert (Files.Model.Quick_Look.Scroll_X (Slid) = 20
                          and then Files.Model.Quick_Look.Scroll_Y (Slid) = 20,
                          "scrolled to its end");
                  Files.Controller.Zoom_Preview (Slid, Integer'First);
                  Files.Controller.Zoom_Preview (Slid, 5, Held => True, At_X => 0, At_Y => 0);
                  Assert (Files.Model.Quick_Look.Zoom (Slid) = 400
                          and then Files.Model.Quick_Look.Scroll_X (Slid) = 0
                          and then Files.Model.Quick_Look.Scroll_Y (Slid) = 0,
                          "zoomed in at its top left, that is shown");
               end;
               --  A drag of a thumb scrolls to where it is put, within the image.
               Files.Controller.Scroll_To (Own, Files.Input_Actions.Scroll_Preview_Down, 3);
               Files.Controller.Scroll_To (Own, Files.Input_Actions.Scroll_Preview_Across, 99);
               Assert (Files.Model.Quick_Look.Scroll_Y (Own) = 3 and then Files.Model.Quick_Look.Scroll_X (Own) = 13
                       and then First_Shown = 3 * 16 + 13,
                       "a dragged thumb scrolls the image, no further than its edge");
               declare
                  Bars : constant Files.Rendering.Layouts.Dialogs.Preview_Bars :=
                    Files.Rendering.Layouts.Dialogs.Calculate_Preview_Bars
                      (Files.Rendering.Testing.Build_Snapshot (Own).Quick_Look,
                       (X => 0, Y => 0, Width => 220, Height => 130,
                        Content_X => 10, Content_Y => 20, Content_Width => 200, Content_Height => 100,
                        Body_Y => 20, others => <>),
                       Layout, 20);
               begin
                  Assert (Bars.Down.Visible and then Bars.Across.Visible
                          and then Bars.Down.Maximum = 14 and then Bars.Across.Maximum = 13,
                          "both bars show, each as far as the image scrolls that way");
                  Assert (Bars.Down.Track_X + Bars.Down.Thickness = 220 and then Bars.Down.Track_Y = 20
                          and then Bars.Across.Track_X = 0
                          and then Bars.Across.Track_Y + Bars.Across.Thickness = 130,
                          "along the panel's right and bottom edges, no margin beside them");
                  Assert (Bars.Down.Track_Y + Bars.Down.Track_Length = Bars.Across.Track_Y
                          and then Bars.Across.Track_X + Bars.Across.Track_Length = Bars.Down.Track_X,
                          "each stopping where the other begins");

                  --  In a right-to-left window the bar is turned round and
                  --  the image is not: its thumb is placed from the end, and
                  --  the pointer's columns are the image's own.
                  declare
                     use Files.Rendering.Layouts.Dialogs;
                     Panel  : constant Quick_Look_Layout :=
                       (X => 0, Y => 0, Width => 220, Height => 130,
                        Content_X => 10, Content_Y => 20, Content_Width => 200, Content_Height => 100,
                        Body_Y => 20, others => <>);
                     Turned : Preview_Bars;
                  begin
                     Files_Suite.Support.Assert_Equal (Preview_Column (Panel, 10), 0, "the content's first column");
                     Guikit.Mirroring.Set_Mirrored_Layout (True);
                     Turned := Calculate_Preview_Bars
                       (Files.Rendering.Testing.Build_Snapshot (Own).Quick_Look, Panel, Layout, 20);
                     Files_Suite.Support.Assert_Equal (Preview_Column (Panel, 209), 0, "mirrored, it is the last");
                     Files_Suite.Support.Assert_Equal (Preview_Column (Panel, 10), 199, "and the last the first");
                     Guikit.Mirroring.Set_Mirrored_Layout (False);
                     Assert (Bars.Across.Thumb_Offset + Bars.Across.Thumb_Length = Bars.Across.Track_Length
                             and then not Bars.Across.Turned,
                             "scrolled to the right end the thumb is at the track's end");
                     Assert (Turned.Across.Turned and then Turned.Across.Thumb_Offset = 0
                             and then Turned.Down = Bars.Down,
                             "mirrored, at its beginning, which is drawn on the right");
                  exception
                     when others =>
                        Guikit.Mirroring.Set_Mirrored_Layout (False);
                        raise;
                  end;
               end;
               Files.Controller.Set_Preview_Box (Own, Width => 20, Height => 20);
               Assert (Files.Model.Quick_Look.View_Width (Own) = 16 and then First_Shown = 0,
                       "a box larger than the image shows all of it");
               Files.Controller.Zoom_Preview (Own, 1);
               Assert (not Files.Model.Quick_Look.Full_Size (Own), "a zoom step fits the image again");
            end;
         end;
         Files.Model.Quick_Look.Close (Own);
         Assert (Files.Controller.End_Preview_Window (Own), "a closed preview closes its window");
      end;
   end Test_Quick_Look_Model_State;

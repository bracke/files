with Interfaces;
with Files.Application.Kept_Documents.Testing;
with Files.Application.Window_Polls;
with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Document_Text;
with Files.Documents;
with Files.Events;
with Files.Input_Actions;
with Files.Model.Quick_Look;
with Files.Quick_Look;
with Files.Quick_Look.Preparation;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Testing;
with Files.UI_Types;
with Files.File_System.Search;
with Files_Suite.Listings;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
with Guikit.Input;
separate (Files_Suite.Thumbnails)
   --  A PDF previewed in its own window: its pages drawn off the thread as
   --  large as they are shown, turned by the keys, the wheel and the
   --  toolbar, zoomed by drawing them anew, and searched across pages. One
   --  that is no PDF falls back to what is known of the file.
   procedure Test_Quick_Look_Pages (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package QL renames Files.Model.Quick_Look;
      use type Files.Quick_Look.Content_Kind;
      use type Files.Input_Actions.Input_Action_Kind;
      use type Files.UI_Types.Focus_Target;

      Key    : constant Files.Application.Window_Key := 131;
      LF     : constant String := [ASCII.LF];
      Width  : constant Natural := 900;
      Height : constant Natural := 700;
      LH     : constant Positive := 20;

      function Img (Value : Natural) return String is (Natural'Image (Value) (2 .. Natural'Image (Value)'Last));

      --  Three pages, 200 x 280 points, each with a line of text, with a
      --  correct cross-reference table -- or one that also lists a tenth
      --  object, in use but nowhere (at offset 0), as macOS writes some.
      function Three_Pages (Stray_Entry : Boolean := False) return String is
         Size    : constant Positive := (if Stray_Entry then 11 else 10);
         Text    : Ada.Strings.Unbounded.Unbounded_String := To_Unbounded_String ("%PDF-1.4" & LF);
         Offsets : array (1 .. 9) of Natural := [others => 0];

         procedure Add (Object : Positive; Content : String) is
         begin
            Offsets (Object) := Length (Text);
            Append (Text, Img (Object) & " 0 obj" & LF & Content & LF & "endobj" & LF);
         end Add;

         procedure Add_Page (Object : Positive; Line : String) is
            Content : constant String := "BT /F1 20 Tf 10 200 Td (" & Line & ") Tj ET" & LF;
         begin
            Add (Object,
                 "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 280] /Contents " & Img (Object + 1)
                 & " 0 R /Resources << /Font << /F1 9 0 R >> >> >>");
            Add (Object + 1,
                 "<< /Length " & Img (Content'Length) & " >>" & LF & "stream" & LF & Content & "endstream");
         end Add_Page;

         Xref_At : Natural;
      begin
         Add (1, "<< /Type /Catalog /Pages 2 0 R >>");
         Add (2, "<< /Type /Pages /Kids [3 0 R 5 0 R 7 0 R] /Count 3 >>");
         Add_Page (3, "alpha needle");
         Add_Page (5, "nothing here");
         Add_Page (7, "Needle and needle");
         Add (9, "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>");
         Xref_At := Length (Text);
         Append (Text, "xref" & LF & "0 " & Img (Size) & LF & "0000000000 65535 f " & LF);
         for Offset of Offsets loop
            Append (Text, String'(1 .. 10 - Img (Offset)'Length => '0') & Img (Offset) & " 00000 n " & LF);
         end loop;
         if Stray_Entry then
            Append (Text, "0000000000 00000 n " & LF);
         end if;
         Append (Text, "trailer" & LF & "<< /Size " & Img (Size) & " /Root 1 0 R >>" & LF
                 & "startxref" & LF & Img (Xref_At) & LF
                 & "%%EOF" & LF);
         return To_String (Text);
      end Three_Pages;

      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : Files.Model.Window_Model;
      Own      : Files.Model.Window_Model;

      function Page return Natural is (QL.Content_Of (Own).Page);

      --  Poll as the window does, until what is shown is drawn and read.
      procedure Settle is
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Window_Polls.Poll_Quick_Look (Own, Key);
            exit when QL.Wanted_Page (Own).Page = 0 and then QL.Wanted_Text (Own) = 0;
         end loop;
         Assert (QL.Wanted_Page (Own).Page = 0 and then QL.Wanted_Text (Own) = 0, "the reader answers");
      end Settle;

      procedure Press (Code : Guikit.Input.Key_Code) is
         Result : constant Files.Controller.Controller_Result :=
           Files.Controller.Testing.Handle_Key (Own, Settings, Code, Guikit.Input.No_Modifiers);
         pragma Unreferenced (Result);
      begin
         Settle;
      end Press;

      procedure Wheel (Down : Integer) is
      begin
         Files.Controller.Pan_Preview (Own, Right => 0, Down => Down);
         Settle;
      end Wheel;

      procedure Preview (Name : String) is
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Settings);
      begin
         Files.Model.Initialize (Source, Root, Load.Items, Root);
         Files_Suite.Support.Models.Select_Name (Source, Name);
         QL.Open (Source, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Source)));
         Files.Controller.Open_Preview_Window (Source, Own, Settings);
         Files.Controller.Set_Preview_Box (Own, Width => 400, Height => 280);
         Settle;
      end Preview;

      --  How many of the pixels shown a marker went over: paper gone yellow.
      function Marked return Natural is
         Pixels : constant Guikit.Shared_Bytes.Bytes := QL.View_Pixels (Own);
         Count  : Natural := 0;
      begin
         for Index in 0 .. Guikit.Shared_Bytes.Length (Pixels) / 4 - 1 loop
            if Natural (Guikit.Shared_Bytes.Element (Pixels, Index * 4 + 1)) > 200
              and then Natural (Guikit.Shared_Bytes.Element (Pixels, Index * 4 + 3)) < 120
            then
               Count := Count + 1;
            end if;
         end loop;
         return Count;
      end Marked;
   begin
      Reset_Root;
      Write_Binary_File (Join (Root, "three.pdf"), Three_Pages);
      Write_Binary_File (Join (Root, "stray.pdf"), Three_Pages (Stray_Entry => True));
      Write_File (Join (Root, "false.pdf"), "not a PDF at all" & LF);
      if Ada.Directories.Exists ("../share/pdf-fonts/NimbusSans-Regular.otf") then
         Files.Documents.Set_Font_Directory (Ada.Directories.Full_Name ("../share/pdf-fonts"));
      end if;

      --  A page's text and where it is on the page.
      declare
         Read : constant Files.Documents.Text_Read :=
           Files.Documents.Read_Text (Join (Root, "three.pdf"), 1, For_Time => 60.0);
         Box  : Files.Document_Text.Page_Box;
      begin
         Files_Suite.Support.Assert_Equal (Read.Page_Count, 3, "the document has three pages");
         Files_Suite.Support.Assert_Equal (Natural (Read.Pages.Length), 3, "all are read in the time given");
         Files_Suite.Support.Assert_Equal (To_String (Read.Pages (1).Text), "alpha needle", "the first page's text");
         Box := Files.Document_Text.Boxes_Of (Read.Pages (1), 7, 12).First_Element;
         Files_Suite.Support.Assert_Equal
           (Natural (Files.Document_Text.Boxes_Of (Read.Pages (1), 7, 12).Length), 1, "a word is one box");
         Assert (Natural (Box.Left) in 15_000 .. 30_000 and then Natural (Box.Right) in 35_000 .. 50_000
                 and then Natural (Box.Top) in 11_000 .. 18_000 and then Natural (Box.Bottom) in 18_000 .. 22_000,
                 "where it is on the page");
         Files_Suite.Support.Assert_Equal
           (Files.Document_Text.Pixel_Of (Files.Document_Text.Whole, 60_000), 60_000,
            "the end of a page drawn larger than 32-bit products hold is its end");
         Files_Suite.Support.Assert_Equal
           (Files.Documents.Read_Text (Join (Root, "false.pdf"), 1).Page_Count, 0, "no PDF has no pages");
      end;

      --  The page fitted to the box, pixel for pixel.
      Preview ("three.pdf");
      Assert (QL.Shows_Pages (Own) and then QL.Is_Searchable (Own), "a PDF's preview has pages to turn and search");
      Files_Suite.Support.Assert_Equal (QL.Content_Of (Own).Page_Count, 3, "three of them");
      Files_Suite.Support.Assert_Equal (QL.Content_Of (Own).Image_Height, 280, "drawn as high as the box");
      Files_Suite.Support.Assert_Equal (QL.Content_Of (Own).Image_Width, 200, "and no wider than it is");

      --  Turned by the keys and the wheel, and no further than its ends.
      Press (Guikit.Input.Key_Page_Down);
      Files_Suite.Support.Assert_Equal (Page, 2, "Page Down shows the next page");
      Files_Suite.Support.Assert_Equal (QL.Content_Of (Own).Image_Page, 2, "and its pixels are drawn");
      Wheel (1);
      Wheel (1);
      Files_Suite.Support.Assert_Equal (Page, 3, "the wheel goes on to the last and stops there");
      Wheel (-1);
      Files_Suite.Support.Assert_Equal (Page, 2, "and back");
      Press (Guikit.Input.Key_End);
      Files_Suite.Support.Assert_Equal (Page, 3, "End shows the last page");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Next_Preview_Page_Command, Own)
              and then Files.Commands.Status.Is_Enabled (Files.Commands.Previous_Preview_Page_Command, Own),
              "from which there is only the way back");
      Press (Guikit.Input.Key_Home);
      Files_Suite.Support.Assert_Equal (Page, 1, "Home shows the first");

      --  Drawn: the page buttons with the page between them, and a click.
      declare
         Snap   : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Frame  : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH);
         Layout : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
             (Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH), LH,
              Whole => Snap.Preview_Window, Sound => False);
         Next   : constant Files.Rendering.Layouts.Dialogs.Preview_Button_Box :=
           Layout.Buttons (Files.Rendering.Layouts.Dialogs.Next_Page_Button);
         Field  : constant Files.Rendering.Layouts.Field_Text_Region :=
           Files.Rendering.Layouts.Dialogs.Preview_Search_Region (Width, LH);
         Click  : constant Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Click
             (Snapshot => Snap, Frame => Frame, X => Next.X + 3, Y => Next.Y + 3,
              Width => Width, Height => Height, Line_Height => LH);
      begin
         Assert ((for some Item of Frame.Overlay_Text => Item.Text = To_Unbounded_String ("1/3")),
                 "the toolbar says which page of how many");
         Assert (Next.Width > 0 and then Layout.Page_Label.X + Layout.Page_Label.Width = Next.X
                 and then Next.X + Next.Width <= Field.Field_X,
                 "between the page buttons, clear of the search field");
         Assert (Click.Kind = Files.Input_Actions.Command_Input_Action
                 and then Click.Command = Files.Commands.Next_Preview_Page_Command, "the button turns the page");
         Assert ((for some Icon of Frame.Icons =>
                    Icon.Thumbnail_Width = 200 and then Icon.Draw_Width = 200 and then Icon.Draw_Height = 280),
                 "the page is drawn unscaled");

         --  A tooltip over the page: a level of its own, over the page.
         declare
            use Files.Rendering.Layouts.Dialogs;
            Hovered : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands
                (Snap, 400, 330, LH,
                 (Has_Hover => True,
                  Hover_X   => Layout.Buttons (Full_Size_Button).X + 3,
                  Hover_Y   => Layout.Buttons (Full_Size_Button).Y + 3,
                  others    => <>));
         begin
            Assert (not Hovered.Overlay_Levels.Is_Empty
                    and then Hovered.Overlay_Levels.Last_Element.Icons =
                      [for Icon of Hovered.Icons => (if Icon.Overlay then 1 else 0)]'Reduce ("+", 0)
                    and then Hovered.Overlay_Levels.Last_Element.Rectangles
                             < Natural (Hovered.Overlay_Rectangles.Length)
                    and then Hovered.Overlay_Levels.Last_Element.Glyphs < Natural (Hovered.Overlay_Text.Length),
                    "a tooltip's box covers the page");
         end;
      end;

      --  Zoomed in, the page is drawn larger and scrolled, then turned.
      Files.Controller.Zoom_Preview (Own, 3);
      Assert (QL.Full_Height (Own) = 560 and then QL.View_Height (Own) = 280,
              "it is larger at once, before it is drawn for that");
      Settle;
      Files_Suite.Support.Assert_Equal (QL.Zoom (Own), 200, "three steps are twice as large");
      Files_Suite.Support.Assert_Equal (QL.Full_Height (Own), 560, "drawn twice as large, not stretched");
      Files_Suite.Support.Assert_Equal (QL.Scroll_Y (Own), 0, "from its top");
      Wheel (1);
      Assert (Page = 1 and then QL.Scroll_Y (Own) > 0, "the wheel scrolls it");
      Wheel (64);
      Assert (Page = 1 and then QL.Scroll_Y (Own) = 280, "to its end");
      Wheel (1);
      Assert (Page = 2 and then QL.Scroll_Y (Own) = 0, "and then to the next page's top");
      Wheel (-1);
      Assert (Page = 1 and then QL.Scroll_Y (Own) = 280, "and back to the end of the one before");

      --  Past the largest a page is drawn it still grows, and shrinks at once.
      Files.Controller.Set_Preview_Zoom (Own, 800);
      Files_Suite.Support.Assert_Equal (QL.Full_Height (Own), 2_240, "eight times the box");
      Assert (QL.Wanted_Page (Own).Page = 1, "to be drawn for that");
      Settle;
      declare
         Whole  : constant Files.Documents.Page_Image :=
           Files.Documents.Draw_Page (Join (Root, "three.pdf"), 1, QL.Full_Width (Own), QL.Full_Height (Own));
         Shown  : constant Guikit.Shared_Bytes.Bytes := QL.View_Pixels (Own);
         Across : constant Natural := QL.View_Width (Own) * 4;
      begin
         Files_Suite.Support.Assert_Equal (Whole.Image.Width, QL.Full_Width (Own), "a whole page to compare with");
         Assert (Across > 0 and then Guikit.Shared_Bytes.Length (Shown) = Across * QL.View_Height (Own)
                 and then (for all Index in 0 .. Guikit.Shared_Bytes.Length (Shown) - 1 =>
                             Interfaces."=" (Guikit.Shared_Bytes.Element (Shown, Index + 1),
                               Whole.Image.Pixels
                                 ((QL.Scroll_Y (Own) + Index / Across) * Whole.Image.Width * 4
                                  + QL.Scroll_X (Own) * 4 + Index mod Across + 1))),
                 "the part shown is as sharp as the whole page drawn that large");
      end;
      Wheel (1);
      Assert (QL.Scroll_Y (Own) > 0 and then QL.Wanted_Page (Own).Page = 0, "and is again once scrolled");
      Wheel (-64);
      Files.Controller.Set_Preview_Box (Own, 400, 1_400);
      Files_Suite.Support.Assert_Equal (QL.Full_Width (Own), 3_200, "of a larger one, fitted across");
      Files.Controller.Set_Preview_Box (Own, 4_000, 1_400);
      Assert (QL.Full_Height (Own) in 11_199 .. 11_201 and then QL.View_Height (Own) = 1_400,
              "as large as the zoom says, whatever it is drawn at");
      declare
         --  How high the page is drawn at a zoom, from the pixels there are.
         function Drawn_At (Percent : Positive) return Natural is
         begin
            Files.Controller.Set_Preview_Zoom (Own, Percent);
            for Icon of Files.Rendering.Build_Frame_Commands
              (Files.Rendering.Testing.Build_Snapshot (Own), Width, Height, LH).Icons
            loop
               if Icon.Thumbnail_Height = 280 then
                  return Icon.Draw_Height;
               end if;
            end loop;
            return 0;
         end Drawn_At;

         Fitted : constant Natural := Drawn_At (100);
      begin
         Assert (Fitted > 280, "fitted, the page is stretched to a larger window at once");
         Files_Suite.Support.Assert_Equal (Drawn_At (50), Fitted / 2, "and zoomed out it is smaller at once");
      end;
      Files.Controller.Set_Preview_Box (Own, Width => 400, Height => 280);
      Files.Controller.Set_Preview_Zoom (Own, 100);
      Settle;

      --  The next page is drawn before it is turned to.
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Application.Window_Polls.Poll_Quick_Look (Own, Key);
         exit when QL.Wanted_Ahead (Own).Page = 0;
      end loop;
      QL.Turn_Page (Own, Forward => True);
      Assert (Page = 2 and then QL.Wanted_Page (Own).Page = 0 and then QL.Content_Of (Own).Image_Page = 2,
              "so it is there at once");
      Assert (QL.Wanted_Ahead (Own).Page = 3, "and the one after it is asked for");
      QL.Turn_Page (Own, Forward => False);
      Settle;
      Files.Controller.Set_Preview_Zoom (Own, 200);
      Settle;

      --  The folder listed again closes and opens the preview: the page
      --  stays as it was, at full size as zoomed in.
      declare
         procedure Refresh (Message : String) is
            Wide     : constant Natural := QL.View_Width (Own);
            High     : constant Natural := QL.Full_Height (Own);
            Scrolled : constant Natural := QL.Scroll_Y (Own);
            Before   : constant Guikit.Shared_Bytes.Bytes := QL.View_Pixels (Own);
            Item     : constant Files.File_System.Directory_Item := Files.Model.Selection.Selected_Item (Own);
         begin
            Assert (Scrolled > 0 and then Wide > 0, Message & ", scrolled down");
            QL.Close (Own);
            QL.Open (Own, Files.Quick_Look.Preparation.Prepare (Item));
            Assert (QL.Full_Height (Own) = High and then QL.Scroll_Y (Own) = Scrolled
                    and then QL.View_Width (Own) = Wide
                    and then Guikit.Shared_Bytes.Length (QL.View_Pixels (Own)) = Guikit.Shared_Bytes.Length (Before)
                    and then (for all Index in 1 .. Guikit.Shared_Bytes.Length (Before) =>
                                Interfaces."=" (Guikit.Shared_Bytes.Element (QL.View_Pixels (Own), Index),
                                                Guikit.Shared_Bytes.Element (Before, Index))),
                    Message & ", it goes on as it was");
         end Refresh;
      begin
         Wheel (1);
         Refresh ("zoomed in");
         Files.Controller.Set_Preview_Box (Own, Width => 400, Height => 100);
         QL.Toggle_Full_Size (Own);
         Settle;
         Wheel (1);
         Refresh ("at full size");
         QL.Toggle_Full_Size (Own);
         Files.Controller.Set_Preview_Box (Own, Width => 400, Height => 280);
         Settle;
      end;
      Wheel (-64);

      --  A press on the page selects its text; with Ctrl it takes hold of it.
      declare
         use type Files.Input_Actions.Scroll_Target;
         Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH);

         function Pressed (Ctrl : Boolean) return Files.Input_Actions.Input_Action is
           (Files.Events.Translate_Click
              (Snapshot => Snap, Frame => Frame, X => Width / 2, Y => Height / 2, Width => Width, Height => Height,
               Modifiers => [Guikit.Input.Control_Key => Ctrl, others => False], Line_Height => LH));
      begin
         Assert (Pressed (Ctrl => False).Kind = Files.Input_Actions.Preview_Text_Input_Action, "a press selects");
         Assert (Pressed (Ctrl => True).Kind = Files.Input_Actions.Scrollbar_Drag_Begin_Input_Action
                 and then Pressed (Ctrl => True).Scroll_Area = Files.Input_Actions.Scroll_Preview_Image,
                 "with Ctrl it drags the page");
      end;

      --  Searched from the page shown, across pages and round the end.
      QL.Focus_Search (Own);
      Assert (Files.Model.Focus (Own) = Files.UI_Types.Focus_Preview_Search, "the search field takes the keyboard");
      QL.Set_Search_Text (Own, "needle");
      Settle;
      Files_Suite.Support.Assert_Equal (Natural (QL.Matches (Own).Length), 3, "every page is searched");
      Assert (QL.Current_Match (Own) = 1 and then Page = 1, "from the page shown on");
      Assert (Marked > 0, "the match is marked on the page");
      Press (Guikit.Input.Key_F3);
      Assert (QL.Current_Match (Own) = 2 and then Page = 3, "F3 turns to the next match's page");
      Assert (Marked > 0 and then QL.Scroll_Y (Own) < 280, "scrolled to where it is");
      Files.Controller.Zoom_Preview (Own, Integer'First);
      Settle;
      Assert (Page = 3 and then Marked > 0, "fitted again, it is marked all the same");
      Press (Guikit.Input.Key_F3);
      Press (Guikit.Input.Key_F3);
      Assert (QL.Current_Match (Own) = 1 and then Page = 1, "past the last match comes the first");
      Press (Guikit.Input.Key_Escape);
      Assert (QL.Is_Open (Own) and then QL.Matches (Own).Is_Empty and then Marked = 0,
              "Escape ends the search and takes its marks away");

      --  A page's text, read as it is shown, selected by points on the page.
      Press (Guikit.Input.Key_Page_Down);
      declare
         Read : constant Files.Document_Text.Page_Text :=
           Files.Documents.Read_Text (Join (Root, "three.pdf"), 2, For_Time => 60.0).Pages.First_Element;

         --  The middle of a character's left quarter: before it.
         function Before (Byte : Positive) return Files.Quick_Look.Text_Spot is
            Box : constant Files.Document_Text.Page_Box :=
              Files.Document_Text.Boxes_Of (Read, Byte, Byte).First_Element;
         begin
            return (Page_X => (3 * Natural (Box.Left) + Natural (Box.Right)) / 4,
                    Page_Y => (Natural (Box.Top) + Natural (Box.Bottom)) / 2, others => <>);
         end Before;
      begin
         Assert (QL.Has_Text (Own) and then not QL.Search_Goes_On (Own),
                 "the page shown has its text without a search");
         QL.Press_Text (Own, Before (9), Files.Quick_Look.By_Character);
         QL.Extend_Selection (Own, (Page_X => Files.Document_Text.Whole, Page_Y => 0, others => <>));
         Files_Suite.Support.Assert_Equal
           (QL.Selected_Text (Own, LF), "here", "a drag past the line's end selects to it");
         Settle;
         declare
            Pixels : constant Guikit.Shared_Bytes.Bytes := QL.View_Pixels (Own);
         begin
            Assert ((for some Index in 0 .. Guikit.Shared_Bytes.Length (Pixels) / 4 - 1 =>
                       Natural (Guikit.Shared_Bytes.Element (Pixels, Index * 4 + 1)) < 170
                       and then Natural (Guikit.Shared_Bytes.Element (Pixels, Index * 4 + 3)) > 240),
                    "marked in blue on the page");
         end;
         QL.Press_Text (Own, Before (10), Files.Quick_Look.By_Word);
         Files_Suite.Support.Assert_Equal (QL.Selected_Text (Own, LF), "here", "a double click its word");
         QL.Press_Text (Own, Before (10), Files.Quick_Look.By_Line);
         Files_Suite.Support.Assert_Equal (QL.Selected_Text (Own, LF), "nothing here", "a third its line");
         Press (Guikit.Input.Key_Page_Up);
         Assert (not QL.Has_Selection (Own), "another page has nothing selected");
         QL.Select_All_Text (Own);
         Files_Suite.Support.Assert_Equal (QL.Selected_Text (Own, LF), "alpha needle", "all of a page is its own text");
         Press (Guikit.Input.Key_Escape);
         Assert (QL.Is_Open (Own) and then not QL.Has_Selection (Own), "Escape clears it");
      end;

      --  Lines on a page, by where their characters are: two of them, and a
      --  second column beside the first.
      declare
         Two : Files.Document_Text.Page_Text;
         First : Positive;
         Last  : Natural;

         procedure Add (Text : String; Left, Top : Natural) is
         begin
            if Length (Two.Text) > 0 then
               Append (Two.Text, " ");
               Two.Boxes.Append (Files.Document_Text.Page_Box'(others => <>));
            end if;
            for Index in Text'Range loop
               Append (Two.Text, Text (Index));
               Two.Boxes.Append
                 (Files.Document_Text.Page_Box'
                    (Left   => Interfaces.Unsigned_16 (Left + 100 * (Index - Text'First)),
                     Right  => Interfaces.Unsigned_16 (Left + 100 * (Index - Text'First + 1)),
                     Top    => Interfaces.Unsigned_16 (Top),
                     Bottom => Interfaces.Unsigned_16 (Top + 200)));
            end loop;
         end Add;
      begin
         Add ("ab", 1_000, 1_000);
         Add ("cd", 1_000, 1_300);
         Add ("ef", 5_000, 1_000);
         Files_Suite.Support.Assert_Equal
           (Files.Document_Text.Copied (Two, 1, 8, LF), "ab" & LF & "cd" & LF & "ef", "a line on the page is a line");
         Files_Suite.Support.Assert_Equal
           (Files.Document_Text.Copied (Two, 2, 4, LF), "b" & LF & "c", "a piece begins and ends in one");
         Files_Suite.Support.Assert_Equal
           (Files.Document_Text.Place_At (Two, 1_010, 1_350), 4, "the line under the pointer");
         Files_Suite.Support.Assert_Equal
           (Files.Document_Text.Place_At (Two, 4_900, 1_100), 7, "the nearer column");
         Files_Suite.Support.Assert_Equal
           (Files.Document_Text.Place_At (Two, 60_000, 60_000), 6, "under the last line, its end");
         Files.Document_Text.Line_At (Two, 5, First, Last);
         Assert (First = 4 and then Last = 5, "the line a place is on");
         Files_Suite.Support.Assert_Equal
           (Files.Document_Text.Place_At ((others => <>), 5, 5), 1, "a page without text has one place");
      end;

      --  A content search reads the pages, and its result opens at the page.
      declare
         Search : constant Files.File_System.Search.Recursive_Search_Result :=
           Files_Suite.Listings.Search_Contents (Root, "nothing", Settings);
      begin
         Assert (Search.Success and then Search.Incomplete, "a PDF that cannot be read leaves the answer incomplete");
         Files_Suite.Support.Assert_Equal (Natural (Search.Items.Length), 2, "both PDFs with the word are found");
         for Item of Search.Items loop
            Assert (Item.Found.On_Page and then Item.Found.Number = 2, "on their second page");
         end loop;
         Files.Model.Initialize (Source, Root, Search.Items, Root);
         Files_Suite.Support.Models.Select_Name (Source, "three.pdf");
         QL.Open (Source, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Source)));
         Files.Controller.Open_Preview_Window (Source, Own, Settings);
         Files.Controller.Set_Preview_Box (Own, Width => 400, Height => 280);
         Settle;
         Files_Suite.Support.Assert_Equal (Page, 2, "the preview opens at that page");
         Assert (QL.Search_Text (Own) = "nothing" and then QL.Current_Match (Own) = 1 and then Marked > 0,
                 "with the word marked");
      end;

      --  A selected PDF is got ready, taken over by its preview, and closed
      --  once it is neither selected nor shown.
      declare
         use Files.Application.Kept_Documents;
         Browser : constant Files.Application.Window_Key := 132;
         Load    : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Settings);

         procedure Select_And_Poll (Name : String) is
         begin
            Files_Suite.Support.Models.Select_Name (Source, Name);
            Files.Application.Window_Polls.Poll_Quick_Look (Source, Browser);
         end Select_And_Poll;

         procedure Await_Kept (Count : Natural; What : String) is
         begin
            for Attempt in Files_Suite.Support.Timing.Polling loop
               exit when Testing.Kept_Count = Count;
            end loop;
            Files_Suite.Support.Assert_Equal (Testing.Kept_Count, Count, What);
         end Await_Kept;
      begin
         --  The preview still open keeps its own.
         Files.Model.Initialize (Source, Root, Load.Items, Root);
         Select_And_Poll ("three.pdf");
         Await_Kept (1, "a document shown and selected is kept once");
         Select_And_Poll ("stray.pdf");
         Await_Kept (2, "the one selected is got ready beside the one shown");
         Select_And_Poll ("false.pdf");
         Files.Application.Window_Polls.Poll_Quick_Look (Source, Browser);
         Select_And_Poll ("three.pdf");
         Await_Kept (1, "one no longer selected is closed");
         QL.Close (Own);
         Files.Application.Window_Polls.Poll_Quick_Look (Own, Key);
         Await_Kept (1, "closing the preview keeps the one selected");
         Files.Model.Selection.Clear (Source);
         Files.Application.Window_Polls.Poll_Quick_Look (Source, Browser);
         Await_Kept (0, "neither shown nor selected, it is closed");
      end;

      --  A document kept open holds up nobody: its file is renamed, and one
      --  put in its place is read anew.
      declare
         Kept  : Files.Documents.Open_Document;
         Drawn : Files.Documents.Page_Image;
         Path  : constant String := Join (Root, "kept.pdf");

         procedure Draw (Page : Positive) is
         begin
            Files.Documents.Draw_Page (Kept, Path, "stamp", Page, 200, 280, (others => <>), Drawn);
         end Draw;
      begin
         Write_Binary_File (Path, Three_Pages);
         Draw (1);
         Assert (Drawn.Image.Available and then Files.Documents.Is_Open (Kept),
                 "a page is drawn and the document kept");
         Draw (2);
         Assert (Drawn.Image.Available, "so is the next, the file taken up again");
         Ada.Directories.Rename (Path, Join (Root, "moved.pdf"));
         Draw (3);
         Assert (not Drawn.Image.Available, "a file that is gone is not drawn");
         Write_Binary_File (Path, Three_Pages (Stray_Entry => True));
         Draw (3);
         Assert (Drawn.Image.Available, "another in its place is");
         Ada.Directories.Delete_File (Path);
         Ada.Directories.Delete_File (Join (Root, "moved.pdf"));
      end;

      --  A damaged list of objects is mended, and the pages shown.
      Preview ("stray.pdf");
      Files_Suite.Support.Assert_Equal (QL.Content_Of (Own).Page_Count, 3, "a damaged PDF's pages are found");
      Files_Suite.Support.Assert_Equal (QL.Content_Of (Own).Image_Height, 280, "and drawn");

      --  No PDF: what is known of the file.
      Preview ("false.pdf");
      Assert (QL.Content_Of (Own).Kind = Files.Quick_Look.Info_Content and then not QL.Shows_Pages (Own)
              and then not QL.Is_Searchable (Own), "a false .pdf shows what is known of the file");
      Files.Documents.Set_Font_Directory ("");
   exception
      when others =>
         Files.Documents.Set_Font_Directory ("");
         raise;
   end Test_Quick_Look_Pages;

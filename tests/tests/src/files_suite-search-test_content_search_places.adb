with Files.File_System.Search.Testing;
with Files.Model.Filtering;
with Files.Model.Info_Pane;
with Files.Model.Quick_Look;
with Files.Preference_Types;
with Files.Quick_Look.Preparation;
with Files.Rendering.Layouts.Details;
with Files.Rendering.Testing;
with Files.Types;
with Files_Suite.Listings;
with Files_Suite.Support.Models;

separate (Files_Suite.Search)
   --  A content search reads a file to its end, whatever its lines and its
   --  encoding, and remembers the line and the text around the first word.
   --  The results show both, and a preview opened on one is at that line,
   --  the word found, though the file is longer than a preview reads.
   procedure Test_Content_Search_Places (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package QL renames Files.Model.Quick_Look;

      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      LF       : constant Character := ASCII.LF;
      Where    : constant String := "Line 3,001: a Needle here";

      function Find (Query : String) return Files.File_System.Search.Recursive_Search_Result is
        (Files_Suite.Listings.Search_Contents (Root, Query, Settings));

      function Only (Query, Name : String) return Files.Types.Text_Place is
         Search : constant Files.File_System.Search.Recursive_Search_Result := Find (Query);
      begin
         Assert (Search.Success and then not Search.Incomplete and then not Search.Truncated,
                 "the search for " & Query & " is complete");
         Files_Suite.Support.Assert_Equal (Natural (Search.Items.Length), 1, "one file has " & Query);
         Files_Suite.Support.Assert_Equal (To_String (Search.Items (1).Name), Name, "the one with " & Query);
         return Search.Items (1).Found;
      end Only;

      Text  : Unbounded_String;
      Place : Files.Types.Text_Place;
   begin
      Reset_Root;
      --  Past the first piece read, and past what a preview holds.
      for Line in 1 .. 3_000 loop
         Append (Text, "nothing to be found on a line such as this one" & LF);
      end loop;
      Append (Text, "a Needle here" & LF & "and a needle there" & LF & "the end" & LF);
      Assert (Length (Text) > 2 * 64 * 1024, "the fixture is longer than a read");
      Write_Binary_File (Join (Root, "long.txt"), To_String (Text));

      Place := Only ("needle", "long.txt");
      Files_Suite.Support.Assert_Equal (Place.Number, 3_001, "the line it is on");
      Files_Suite.Support.Assert_Equal (To_String (Place.Match), "Needle", "the word as the file has it");
      Files_Suite.Support.Assert_Equal (To_String (Place.Around), "a Needle here", "and the text around it");
      Assert (Find ("needle -end").Items.Is_Empty, "an excluded word at the end rules the file out");

      --  One line far longer than a piece, the word across two reads of it.
      declare
         --  Not on the stack, which is 1 MiB on Windows and in CI.
         Wide : Unbounded_String := 1_200_000 * 'x';
      begin
         Replace_Slice (Wide, 524_285, 524_290, "zigzag");
         Write_Binary_File (Join (Root, "wide.txt"), To_String (Wide));
         Place := Only ("zigzag", "wide.txt");
         Files_Suite.Support.Assert_Equal (Place.Number, 1, "the one line there is");
         Assert (Length (Place.Around) < 300, "of which only a piece is kept");
      end;

      --  UTF-16, the word in the second read.
      declare
         Wide : String (1 .. 2 + 2 * 50_000) := [others => ASCII.NUL];
      begin
         Wide (1 .. 2) := Character'Val (16#FF#) & Character'Val (16#FE#);
         for Index in 1 .. 50_000 loop
            Wide (2 * Index + 1) := (if Index mod 100 = 0 then LF else 'x');
         end loop;
         for Index in 1 .. 5 loop
            Wide (2 * (40_010 + Index) + 1) := String'("quark") (Index);
         end loop;
         Write_Binary_File (Join (Root, "wide16.txt"), Wide);
         Files_Suite.Support.Assert_Equal (Only ("quark", "wide16.txt").Number, 401, "UTF-16 has lines too");
      end;

      --  The column is narrow: its text begins just before what was found.
      declare
         Model : Files.Model.Window_Model;
      begin
         Files.Model.Initialize (Model, Root, Find ("zigzag").Items, Root);
         Files.Model.Filtering.Note_Search_Results (Model, Files.UI_Types.Search_Contents, "zigzag");
         Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
         Assert
           ((for some Item of
               Files.Rendering.Build_Frame_Commands
                 (Files.Rendering.Testing.Build_Snapshot (Model), 1_400, 700, 20).Text =>
               Index (Item.Text, "Line 1: ") = 1 and then Index (Item.Text, "zigzag") in 9 .. 24),
            "a long line's place shows the word itself");
      end;

      --  The results: a column, a tooltip and the info pane say where.
      for Mode in Files.Preference_Types.View_Mode loop
         declare
            Model : Files.Model.Window_Model;
         begin
            Files.Model.Initialize (Model, Root, Find ("needle").Items, Root);
            Files.Model.Filtering.Note_Search_Results (Model, Files.UI_Types.Search_Contents, "needle");
            Files.Model.Set_View_Mode (Model, Mode);
            Files_Suite.Support.Models.Select_Name (Model, "long.txt");
            Files.Model.Info_Pane.Toggle_Info_Pane (Model);
            declare
               use type Files.Preference_Types.View_Mode;
               LH      : constant Positive := 20;
               Snap    : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
               Layout  : constant Files.Rendering.Layout_Metrics :=
                 Files.Rendering.Layouts.Calculate_Layout (Snap, 1_400, 700, LH);
               Items   : constant Files.Rendering.Layouts.Placed_Item_Layout :=
                 Files.Rendering.Layouts.Place_Item_Layout (Snap, Layout, LH);
               Row     : constant Files.Rendering.Layouts.Item_Layout := Items.Cells.First_Element;
               Header  : constant Files.Rendering.Layouts.Details.Details_Header_Layout :=
                 Files.Rendering.Layouts.Details.Details_Header_Geometry (Snap, Layout, LH);
               Name    : constant Files.Rendering.Layouts.Detail_Column_Geometry :=
                 Header.Columns (Files.Preference_Types.Name_Column);
               In_Row  : constant Natural :=
                 (if Mode = Files.Preference_Types.Details then Header.Found.X + 5 else Row.X + 5);
               Frame   : constant Files.Rendering.Frame_Commands :=
                 Files.Rendering.Build_Frame_Commands
                   (Snap, 1_400, 700, LH,
                    Pointer => (Hover_X => In_Row, Hover_Y => Row.Y + 5, Has_Hover => True, others => <>));
            begin
               Assert ((for some Tip of Frame.Tooltips => To_String (Tip.Text) =
                         (if Mode = Files.Preference_Types.Details then Where
                          else Ada.Directories.Simple_Name (Root) & ", " & Where)),
                       "the pointer on a result shows where, in " & Mode'Image);
               if Mode = Files.Preference_Types.Details then
                  Assert (Header.Found.Visible and then Header.Folder.Visible
                          and then Name.X + Name.Width = Header.Folder.X
                          and then Header.Folder.X + Header.Folder.Width = Header.Found.X,
                          "the columns stand beside the name");
                  Assert ((for some Item of Frame.Text => To_String (Item.Text) = "Found at"
                             and then Item.X in Header.Found.X .. Header.Found.X + Header.Found.Width),
                          "with its heading");
                  Assert ((for some Item of Frame.Text => Item.X in Header.Found.X .. Header.Found.X + 20
                             and then Index (Item.Text, "Line 3,001") = 1),
                          "and the place in the row");
               else
                  Assert (not Header.Found.Visible or else Mode /= Files.Preference_Types.Details,
                          "no other view has columns");
               end if;
               Assert (To_String (Snap.Selected_Info.First_Element.Item.Found.Match) = "Needle",
                       "the info pane knows the place");
            end;

            --  Listed by name, the same items have no such column.
            Files.Model.Filtering.Note_Search_Results (Model, Files.UI_Types.Search_Names, "needle");
            declare
               Snap : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
            begin
               Assert (not Files.Rendering.Layouts.Details.Details_Header_Geometry
                             (Snap, Files.Rendering.Layouts.Calculate_Layout (Snap, 1_400, 700, 20), 20).Found.Visible,
                       "a search by name has no such column");
            end;
         end;
      end loop;

      --  Quick Look at the place found.
      declare
         Source  : Files.Model.Window_Model;
         Own     : Files.Model.Window_Model;
         Content : Files.Quick_Look.Quick_Look_Content;
      begin
         Files.Model.Initialize (Source, Root, Find ("needle").Items, Root);
         Files_Suite.Support.Models.Select_Name (Source, "long.txt");
         QL.Open (Source, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Source)));
         Files.Controller.Open_Preview_Window (Source, Own, Settings);
         Content := QL.Content_Of (Own);
         Files_Suite.Support.Assert_Equal (Content.First_Line, 2_801, "the part around the place is shown");
         Files_Suite.Support.Assert_Equal
           (To_String (Content.Text_Lines (3_001 - Content.First_Line + 1)), "a Needle here", "with its own lines");
         Files_Suite.Support.Assert_Equal (QL.Search_Text (Own), "Needle", "the word found is looked for");
         Files_Suite.Support.Assert_Equal (Natural (QL.Matches (Own).Length), 2, "in all that is shown");
         Assert (QL.Current_Match (Own) = 1 and then QL.Match_Is_Unrevealed (Own),
                 "the window is to scroll to the first");
         QL.Step_Search (Own, Forward => True);
         Files_Suite.Support.Assert_Equal (QL.Current_Match (Own), 2, "F3 goes on");
         declare
            Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
            Frame : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands (Snap, 900, 600, 20);
         begin
            Assert ((for some Item of Frame.Overlay_Text => To_String (Item.Text) = "2801"),
                    "the lines keep the numbers they have in the file");
         end;
      end;
   end Test_Content_Search_Places;

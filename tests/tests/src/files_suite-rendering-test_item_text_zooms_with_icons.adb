with Files.Preference_Types;
with Files.Rendering.Layouts.Details;
separate (Files_Suite.Rendering)
   --  A view's zoom sizes the text of its items with their icons, and what
   --  is around them keeps the window's text: the names and details are
   --  marked for the zoomed size, the column labels are not.
   procedure Test_Item_Text_Zooms_With_Icons (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      type Zooms is array (Positive range <>) of Positive;
      use Files.Preference_Types;
      LH : constant := 20;

      function Zoomed_To (Mode : View_Mode; Zoom : Positive) return View_Snapshot is
      begin
         return Result : View_Snapshot := Sample_Snapshot (6, Mode) do
            Result.Icon_Zoom := Zoom;
         end return;
      end Zoomed_To;

      function First_Cell (Snapshot : View_Snapshot) return Item_Layout is
        (Calculate_Item_Layout (Snapshot, Calculate_Layout (Snapshot, 1000, 800, LH), LH).First_Element);

      function Zoomed_Count (Frame : Frame_Commands) return Natural is
        ([for Command of Frame.Text => (if Command.Zoomed then 1 else 0)]'Reduce ("+", 0));
   begin
      for Mode in View_Mode loop
         Assert (Item_Line_Height (LH, Mode, 100) = LH, "at 100 percent the text is the window's: " & Mode'Image);
         Assert (Item_Line_Height (LH, Mode, 200) = 2 * LH, "twice the zoom, twice the text: " & Mode'Image);
         Assert (Zoomed_Count (Build_Frame_Commands (Zoomed_To (Mode, 100), 1000, 800, LH)) = 0,
                 "nothing is drawn at another size at 100 percent: " & Mode'Image);
      end loop;
      Assert (Item_Line_Height (LH, Small_Icons, 50) = LH / 2, "small icons' text shrinks with them");
      Assert (Item_Line_Height (LH, Files.Preference_Types.Details, 50) = LH / 2, "so does the details view's");
      Assert (Item_Line_Height (LH, Large_Icons, 50) = LH, "large icons' text is never below the window's");
      Assert (First_Cell (Zoomed_To (Large_Icons, 50)).Icon_Size < First_Cell (Zoomed_To (Large_Icons, 100)).Icon_Size,
              "though the icons shrink");

      --  In the rows, icon and text keep their proportion.
      for Mode in View_Mode loop
         if Mode /= Large_Icons then
            for Zoom of Zooms'(50, 140, 300) loop
               Files_Suite.Support.Assert_Equal
                 (First_Cell (Zoomed_To (Mode, Zoom)).Icon_Size, Item_Line_Height (LH, Mode, Zoom),
                  "the icon is as tall as its line at" & Zoom'Image & " in " & Mode'Image);
            end loop;
         end if;
      end loop;

      --  Details: the header keeps its height, its labels the window's size,
      --  and the rows start right below it.
      declare
         Plain  : constant View_Snapshot := Zoomed_To (Files.Preference_Types.Details, 100);
         Zoomed : constant View_Snapshot := Zoomed_To (Files.Preference_Types.Details, 200);
         Layout : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Zoomed, 1000, 800, LH);
         Header : constant Files.Rendering.Layouts.Details.Details_Header_Layout :=
           Files.Rendering.Layouts.Details.Details_Header_Geometry (Zoomed, Layout, LH);
         Frame  : constant Frame_Commands := Build_Frame_Commands (Zoomed, 1000, 800, LH);
      begin
         Files_Suite.Support.Assert_Equal
           (Header.Height, Files.Rendering.Layouts.Details.Details_Header_Geometry (Plain, Layout, LH).Height,
            "the column header keeps its height");
         Files_Suite.Support.Assert_Equal
           (First_Cell (Zoomed).Y, Header.Content.Y + Header.Height, "the rows start below the header");
         Assert (Frame.Text_Zoom = 200 and then Zoomed_Count (Frame) >= 6, "the rows' texts are drawn at the zoom");
         for Command of Frame.Text loop
            Assert (Command.Zoomed = (Command.Y >= First_Cell (Zoomed).Y and then Command.Y < Layout.Main_Y
                      + Layout.Main_Height and then Command.X >= Layout.Main_X
                      and then Command.X < Layout.Main_X + Layout.Main_Width),
                    "only the rows' text is zoomed: " & To_String (Command.Text));
         end loop;
      end;
   end Test_Item_Text_Zooms_With_Icons;

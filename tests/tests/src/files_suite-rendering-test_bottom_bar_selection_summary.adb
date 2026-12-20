with Files.Rendering.Display_Text;
with Files.Preference_Types;
separate (Files_Suite.Rendering)
   procedure Test_Bottom_Bar_Selection_Summary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      Selected_Word : constant String := Files.Localization.Text ("status.selected");
      One_Mib       : constant Long_Long_Integer := 1024 * 1024;
      Total_Text    : constant String := Files.Rendering.Display_Text.Size_Text (3 * One_Mib);
      Snapshot      : View_Snapshot := Sample_Snapshot (5, Files.Preference_Types.Small_Icons);
      Frame         : Frame_Commands;

      procedure Mark_Selected (Index : Positive; Size : Long_Long_Integer) is
         Item : Item_Snapshot := Snapshot.Items.Element (Index);
      begin
         Item.Selected := True;
         Item.Size_Available := True;
         Item.Size := Size;
         Snapshot.Items.Replace_Element (Index, Item);
      end Mark_Selected;
   begin
      --  Free space is intentionally left unknown so the only size unit that can
      --  appear in the bar originates from the selection summary.
      Snapshot.Free_Space_Known := False;

      --  Neutral state: nothing selected shows the count without a size total.
      Snapshot.Selected_Count := 0;
      Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
      Assert (Frame_Has_Text (Frame, Selected_Word),
              "the bottom bar shows the selection label in the neutral state");
      Assert (not Frame_Has_Text (Frame, Total_Text),
              "the neutral bottom bar shows no selection size total");

      --  Three selected items with known sizes summing to 3 MB. The bottom bar
      --  reads the combined selection total (files plus measured folder sizes),
      --  which Build_Snapshot computes; here the snapshot is built directly, so
      --  set it to the sum.
      Mark_Selected (1, One_Mib);
      Mark_Selected (2, One_Mib);
      Mark_Selected (3, One_Mib);
      Snapshot.Selected_Count := 3;
      Snapshot.Selection_Total_Bytes := 3 * One_Mib;
      Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
      Assert (Frame_Has_Text (Frame, Selected_Word),
              "the bottom bar shows the selection label when items are selected");
      Assert (Frame_Has_Text (Frame, "3"),
              "the bottom bar reflects the selection count");
      Assert (Frame_Has_Text (Frame, Total_Text),
              "the bottom bar shows the summed size of the selected items");

      --  A selected folder still being measured: never the sum so far as
      --  though it were the folder's size ("0 B").
      declare
         Ellipsis : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);
         Zero     : constant String := Files.Rendering.Display_Text.Size_Text (0);
      begin
         Snapshot.Selection_Total_Pending := True;
         Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
         Assert (Frame_Has_Text (Frame, "(" & Total_Text & " " & Ellipsis & ")"),
                 "what is counted so far of a total stands before the ellipsis");
         Snapshot.Selection_Total_Bytes := 0;
         Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
         Assert (Frame_Has_Text (Frame, "(" & Ellipsis & ")"),
                 "with nothing known yet the bar shows only the ellipsis");
         Assert (not Frame_Has_Text (Frame, "(" & Zero),
                 "and no size of nothing");
         Snapshot.Selection_Total_Pending := False;
         Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
         Assert (Frame_Has_Text (Frame, "(" & Zero & ")"),
                 "a measured selection of nothing does say so");
      end;

      --  The totals mode: the bar's field shows the size of everything
      --  listed, and a folder's size cell its full size.
      declare
         Ellipsis : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);
         Listed   : constant String := Files.Rendering.Display_Text.Size_Text (987_654_321);
         Folder   : constant String := Files.Rendering.Display_Text.Size_Text (123_456_789);
         Row      : Item_Snapshot := Snapshot.Items.First_Element;
      begin
         Snapshot.View_Mode := Files.Preference_Types.Details;
         Snapshot.Show_Item_Totals := True;
         Snapshot.Listing_Total_Bytes := 987_654_321;
         Snapshot.Listing_Total_Pending := False;
         Row.Kind := Files.Types.Directory_Item;
         Row.Total_State := Files.Types.Total_Known;
         Row.Total_Bytes := 123_456_789;
         Snapshot.Items.Replace_Element (1, Row);
         Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
         Assert (Frame_Has_Text (Frame, Listed), "the bar shows the size of everything listed");
         Assert (Frame_Has_Text (Frame, Folder), "a folder's size cell shows its full size");
         Row.Total_State := Files.Types.Total_Counting;
         Snapshot.Items.Replace_Element (1, Row);
         Snapshot.Listing_Total_Pending := True;
         Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
         Assert (Frame_Has_Text (Frame, Folder & " " & Ellipsis), "a folder being counted shows its size so far");
         Assert (Frame_Has_Text (Frame, Listed & " " & Ellipsis), "and the bar's total is marked as growing");
      end;
   end Test_Bottom_Bar_Selection_Summary;

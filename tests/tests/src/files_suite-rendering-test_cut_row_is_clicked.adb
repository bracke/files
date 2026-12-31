with Files.Events;
with Files.Input_Actions;
with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  The row after the last whole one is drawn as far as it fits. A click
   --  went past it to the empty view, so a double click opened nothing.
   procedure Test_Cut_Row_Is_Clicked (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Modes : constant array (1 .. 3) of Files.Preference_Types.View_Mode :=
        [Files.Preference_Types.Small_Icons, Files.Preference_Types.Large_Icons, Files.Preference_Types.Details];
      LH    : constant Positive := 20;
      Wide  : constant Positive := 1000;
      Cut   : Natural := 0;
   begin
      for Mode of Modes loop
         for Step in 0 .. 20 loop
            declare
               Height   : constant Natural := 400 + Step * 7;
               Snapshot : constant View_Snapshot := Sample_Snapshot (400, Mode);
               Layout   : constant Guikit.Draw.Layout_Metrics :=
                 Calculate_Layout (Snapshot, Width => Wide, Height => Height, Line_Height => LH);
               Bottom   : constant Natural := Layout.Main_Y + Layout.Main_Height;
               Whole    : constant Placed_Item_Layout := Place_Item_Layout (Snapshot, Layout, LH);
               Frame    : constant Frame_Commands := Build_Frame_Commands (Snapshot, Wide, Height, LH);
               Name     : constant String := Files.Preference_Types.View_Mode'Image (Mode) & Height'Image;

               function Clicked (X, Y : Natural) return Natural is
                  Action : constant Files.Input_Actions.Input_Action :=
                    Files.Events.Translate_Click (Snapshot, Frame, X, Y, Wide, Height, Line_Height => LH);
               begin
                  return
                    (if Action.Kind = Files.Input_Actions.Item_Click_Input_Action then Action.Item_Index else 0);
               end Clicked;
            begin
               for Cell of Shown_Item_Layout (Snapshot, Layout, LH).Cells loop
                  if Cell.Height > 1 and then Files.Rendering.Hit.Item_At (Whole, Cell.X + 1, Cell.Y) = 0 then
                     Cut := Cut + 1;
                     Assert (Cell.Y + Cell.Height <= Bottom, Name & ": it reaches no further than the view");
                     Files_Suite.Support.Assert_Equal
                       (Clicked (Cell.X + Cell.Width / 2, Cell.Y + Cell.Height / 2), Cell.Visible_Index,
                        Name & ": a click on the cut-off item");
                     Files_Suite.Support.Assert_Equal
                       (Files.Events.Translate_Right_Click
                          (Snapshot, Cell.X + Cell.Width / 2, Cell.Y + Cell.Height / 2, Wide, Height, LH).Target_Item,
                        Cell.Visible_Index, Name & ": a right click on it");
                     Files_Suite.Support.Assert_Equal
                       (Clicked (Cell.X + Cell.Width / 2, Bottom), 0, Name & ": below the view there is no item");
                  end if;
               end loop;
            end;
         end loop;
      end loop;
      Assert (Cut > 0, "some rows are cut off");
   end Test_Cut_Row_Is_Clicked;

with Files.Commands;
with Files.Events;
with Files.Input_Actions;
with Files.Preference_Types;
with Files.File_Types;
separate (Files_Suite.Rendering)
   --  Quick Look composites in the overlay layer (on top of the grid), so its
   --  panel background is an overlay rectangle and its preview icon is flagged
   --  as an overlay icon; nothing leaks into the main layer under the grid.
   procedure Test_Quick_Look_Drawn_In_Overlay (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Width  : constant Natural  := 1000;
      Height : constant Natural  := 800;
      LH     : constant Positive := 20;
      Snap   : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
      Layout : Guikit.Draw.Layout_Metrics;
      QL     : Quick_Look_Layout;
      Frame  : Frame_Commands;

      function Panel_Bg_In (Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector) return Boolean is
      begin
         for R of Rects loop
            if R.Color = Pane_Color and then R.X = QL.X and then R.Y = QL.Y
              and then R.Width = QL.Width and then R.Height = QL.Height
            then
               return True;
            end if;
         end loop;
         return False;
      end Panel_Bg_In;

      Icon_Overlay      : Boolean := False;
      A11y_Count       : Natural := 0;
      Dialog_Described : Boolean := False;
   begin
      Snap.Quick_Look.Open := True;
      Snap.Quick_Look.Printable := True;
      Snap.Quick_Look.Kind := Files.Quick_Look.Info_Content;
      Snap.Quick_Look.Name := To_Unbounded_String ("notes.txt");
      Snap.Quick_Look.Icon := Files.File_Types.Text_Icon;
      Layout := Calculate_Layout (Snap, Width, Height, LH);
      QL     := Calculate_Quick_Look_Layout (Layout, LH, Whole => False, Sound => False);
      Frame  := Build_Frame_Commands (Snap, Width, Height, LH);

      Assert (Panel_Bg_In (Frame.Overlay_Rectangles),
              "the quick look panel background is drawn in the overlay layer");
      Assert (not Panel_Bg_In (Frame.Rectangles),
              "the quick look panel background does not leak into the main layer under the grid");

      for Icon of Frame.Icons loop
         if Icon.Overlay then
            Icon_Overlay := True;
         end if;
      end loop;
      Assert (Icon_Overlay, "the quick look preview icon is flagged as an overlay icon");

      for Node of Frame.Accessibility loop
         A11y_Count := A11y_Count + 1;
         Files_Suite.Support.Assert_Inside
           (Node.X, Node.Y, Node.Width, Node.Height, QL.X, QL.Y, QL.Width, QL.Height,
            "Quick Look exposes no background accessibility nodes");
         if Node.Role = Role_Dialog
           and then Node.Description = Snap.Quick_Look.Name
         then
            Dialog_Described := True;
         end if;
      end loop;
      Assert (A11y_Count > 0, "Quick Look retains its own accessibility nodes");
      Assert
        (Dialog_Described,
         "the Quick Look dialog identifies the item currently being previewed");

      --  The toolbar is under the title: Open, Print and Full screen, and Full size
      --  over an image alone, each an icon that names itself to a screen
      --  reader, and a click on it runs its command.
      declare
         function Button_Nodes return Natural is
            Count : Natural := 0;
         begin
            for Node of Frame.Accessibility loop
               if Node.Role = Role_Button and then Node.Y = QL.Buttons (Open_Button).Y then
                  Count := Count + 1;
               end if;
            end loop;
            return Count;
         end Button_Nodes;

         function Click (Button : Preview_Button) return Files.Input_Actions.Input_Action is
           (Files.Events.Translate_Click
              (Snapshot => Snap, Frame => Frame,
               X => QL.Buttons (Button).X + QL.Buttons (Button).Width / 2,
               Y => QL.Buttons (Button).Y + QL.Buttons (Button).Height / 2,
               Width => Width, Height => Height, Line_Height => LH));
      begin
         Assert
           (QL.Toolbar_Y >= QL.Title_Y + LH and then QL.Toolbar_Height = Toolbar_Height (LH)
            and then QL.Body_Y = QL.Toolbar_Y + QL.Toolbar_Height and then QL.Content_Y >= QL.Body_Y,
            "Quick Look's toolbar lies between its title and its content");
         Files_Suite.Support.Assert_Equal (Button_Nodes, 3, "a file's toolbar has three buttons");
         for Button in Open_Button .. Full_Screen_Button loop
            Assert
              ((for some Icon of Frame.Icons =>
                  Icon.Overlay and then Icon.Thumbnail_Width = Icon.Size
                  and then not Icon.Thumbnail_Pixels.Is_Empty
                  and then Icon.X > QL.Buttons (Button).X
                  and then Icon.X + Icon.Size < QL.Buttons (Button).X + QL.Buttons (Button).Width
                  and then Icon.Y > QL.Buttons (Button).Y
                  and then Icon.Y + Icon.Size < QL.Buttons (Button).Y + QL.Buttons (Button).Height),
               "a button's icon is drawn on the panel, inside its button");
         end loop;
         Assert
           ((for all Item of Frame.Overlay_Text =>
               Item.Text /= To_Unbounded_String (Files.Localization.Text ("command.view.full_screen"))),
            "the buttons are icons, not text");
         Assert (Click (Full_Size_Button).Kind = Files.Input_Actions.No_Input_Action,
                 "nothing is hit where an image has its Full size button");
         Snap.Quick_Look.Kind := Files.Quick_Look.Image_Content;
         Frame := Build_Frame_Commands (Snap, Width, Height, LH);
         Files_Suite.Support.Assert_Equal (Button_Nodes, 4, "an image's has Full size too");
         Snap.Quick_Look.Page := 2;
         Snap.Quick_Look.Page_Count := 3;
         Frame := Build_Frame_Commands (Snap, Width, Height, LH);
         Files_Suite.Support.Assert_Equal (Button_Nodes, 6, "a document's its page buttons");
         for Button in Preview_Button loop
            Assert
              (Click (Button).Kind = Files.Input_Actions.Command_Input_Action
               and then Click (Button).Command = Preview_Button_Commands (Button),
               "a click on a toolbar button runs its command");
         end loop;
         Snap.Quick_Look.Kind := Files.Quick_Look.Info_Content;
      end;

      --  The generic info preview used to size its icon from width alone, so a
      --  short panel drew the icon and following metadata through its bottom
      --  border.  Every emitted preview command must fit the compact panel.
      declare
         Compact_W      : constant Natural := 160;
         Compact_H      : constant Natural := 80;
         Compact_Layout : constant Guikit.Draw.Layout_Metrics :=
           Calculate_Layout (Snap, Compact_W, Compact_H, LH);
         Compact_QL     : constant Quick_Look_Layout :=
           Calculate_Quick_Look_Layout (Compact_Layout, LH, Whole => False, Sound => False);
         Compact_Frame  : constant Frame_Commands :=
           Build_Frame_Commands (Snap, Compact_W, Compact_H, LH);
      begin
         Assert
           (Compact_QL.Content_X + Compact_QL.Content_Width
              <= Compact_QL.X + Compact_QL.Width
            and then Compact_QL.Content_Y + Compact_QL.Content_Height
              <= Compact_QL.Y + Compact_QL.Height,
            "the compact Quick Look content box stays inside its panel");
         for Icon of Compact_Frame.Icons loop
            if Icon.Overlay then
               Assert
                 (Icon.X + Icon.Size <= Compact_QL.X + Compact_QL.Width
                  and then Icon.Y + Icon.Size <= Compact_QL.Y + Compact_QL.Height,
                  "a compact Quick Look info icon stays inside the panel");
            end if;
         end loop;
         for Text of Compact_Frame.Overlay_Text loop
            Assert
              (Text.X + Text.Width <= Compact_QL.X + Compact_QL.Width
               and then Text.Y + Text.Height <= Compact_QL.Y + Compact_QL.Height,
               "compact Quick Look text stays inside the panel");
         end loop;
      end;
   end Test_Quick_Look_Drawn_In_Overlay;

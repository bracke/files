with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  Hovering the search bar's button beside the filter field shows its own
   --  tooltip, not the field's in the same toolbar section.
   procedure Test_Scope_Chip_Has_Own_Tooltip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snap  : constant View_Snapshot := Sample_Snapshot (5, Files.Preference_Types.Small_Icons);
      Tip   : constant String :=
        Files.Localization.Text (Files.Commands.Description_Key (Files.Commands.Toggle_Search_Bar_Command)) & " ("
        & Files.Commands.Shortcut_Display_Text
            (Files.Commands.Shortcut_For (Files.Commands.Toggle_Search_Bar_Command)) & ")";
      Frame : constant Frame_Commands := Build_Frame_Commands (Snap, 1400, 800, 20);
      Toolbar : constant Guikit.Layout.Toolbar_Layout := Files.Rendering.Layouts.Main_Toolbar (1400, 20);
      Found : Boolean := False;
   begin
      Assert (Tip'Length > 0, "its tooltip text is localized");
      declare
         CX : constant Natural := Files.Rendering.Layouts.Search_Bar_Button_X (Toolbar) + Toolbar.Button_Width / 2;
         CY : constant Natural := Guikit.Layout.Toolbar_Input_Y (20) + 4;
      begin
         for C of reverse Frame.Tooltips loop
            if CX >= C.X and then CX < C.X + C.Width
              and then CY >= C.Y and then CY < C.Y + C.Height
            then
               --  The last tooltip covering the point wins, as Tooltip_At resolves it.
               Files_Suite.Support.Assert_Equal
                 (To_String (C.Text),
                  Tip,
                  "the topmost tooltip over the search bar's button is its own");
               Found := True;
               exit;
            end if;
         end loop;
         Assert (Found, "a tooltip covers the search bar's button");
         --  The tooltip the hover shows: the chip's, recorded over the
         --  filter field's, not the field's beneath it.
         declare
            Hovered : constant Frame_Commands :=
              Build_Frame_Commands
                (Snap, 1400, 800, 20,
                 Pointer => (Hover_X => CX, Hover_Y => CY, Has_Hover => True, others => <>));
            Shown : Boolean := False;
         begin
            for Row of Hovered.Overlay_Text loop
               declare
                  Text : constant String := To_String (Row.Text);
               begin
                  if Text'Length > 0
                    and then Text'Length <= Tip'Length
                    and then Tip (Tip'First .. Tip'First + Text'Length - 1) = Text
                  then
                     Shown := True;
                  end if;
               end;
            end loop;
            Assert (Shown, "hovering the search bar's button shows its tooltip");
         end;
         --  The same hover while the pointer is still moving shows nothing
         --  yet: the tooltip waits until it rests (Tooltip_Ready).
         declare
            Moving : constant Frame_Commands :=
              Build_Frame_Commands
                (Snap, 1400, 800, 20,
                 Pointer => (Hover_X => CX, Hover_Y => CY, Has_Hover => True, Tooltip_Ready => False,
                             others => <>));
            Hovered_Rest : constant Frame_Commands :=
              Build_Frame_Commands
                (Snap, 1400, 800, 20,
                 Pointer => (Hover_X => CX, Hover_Y => CY, Has_Hover => True, others => <>));
         begin
            Assert
              (Natural (Moving.Overlay_Text.Length) < Natural (Hovered_Rest.Overlay_Text.Length)
               and then Natural (Moving.Overlay_Rectangles.Length) < Natural (Hovered_Rest.Overlay_Rectangles.Length),
               "a pointer that has not rested yet shows no tooltip");
         end;
      end;
   end Test_Scope_Chip_Has_Own_Tooltip;

with Files.Preference_Types;
separate (Files_Suite.Rendering)
   procedure Test_Dialog_Overlays_Expose_Close_Button (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Width  : constant Natural  := 1000;
      Height : constant Natural  := 800;
      LH     : constant Positive := 20;
   begin
      --  Quick Look overlay.
      declare
         Snap   : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Layout : Guikit.Draw.Layout_Metrics;
         QL     : Quick_Look_Layout;
         Close  : Close_Button_Layout;
         Frame  : Frame_Commands;
      begin
         Snap.Quick_Look.Open := True;
         Snap.Quick_Look.Kind := Files.Quick_Look.Info_Content;
         Snap.Quick_Look.Name := To_Unbounded_String ("notes.txt");
         Layout := Calculate_Layout (Snap, Width, Height, LH);
         QL     := Calculate_Quick_Look_Layout (Layout, LH, Whole => False, Sound => False);
         Close  := QL.Close_Button;
         Frame  := Build_Frame_Commands (Snap, Width, Height, LH);
         Assert (Close.Visible, "the quick look overlay hosts a close button");
         Assert
           (Has_Close_Button_Node (Frame, Close),
            "the open quick look overlay emits a close-button accessibility node");
      end;

      --  Color-label picker overlay.
      declare
         Snap   : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Layout : Guikit.Draw.Layout_Metrics;
         Picker : Label_Picker_Layout;
         Close  : Close_Button_Layout;
         Frame  : Frame_Commands;
      begin
         Snap.Label_Picker_Open := True;
         Layout := Calculate_Layout (Snap, Width, Height, LH);
         Picker := Calculate_Label_Picker_Layout (Layout, LH);
         Close  := Panel_Close_Button (Picker.X, Picker.Y, Picker.Width, Picker.Height, LH);
         Frame  := Build_Frame_Commands (Snap, Width, Height, LH);
         Assert (Close.Visible, "the label picker hosts a close button");
         Assert
           (Has_Close_Button_Node (Frame, Close),
            "the open label picker emits a close-button accessibility node");
      end;

      --  Paste-conflict dialog.
      declare
         Snap   : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
         Layout : Guikit.Draw.Layout_Metrics;
         Dialog : Conflict_Dialog_Layout;
         Close  : Close_Button_Layout;
         Frame  : Frame_Commands;
      begin
         Snap.Paste_Conflict_Open := True;
         Snap.Paste_Conflict_Name := To_Unbounded_String ("report.txt");
         Layout := Calculate_Layout (Snap, Width, Height, LH);
         Dialog := Calculate_Conflict_Dialog_Layout (Layout, LH);
         Close  := Panel_Close_Button (Dialog.X, Dialog.Y, Dialog.Width, Dialog.Height, LH);
         Frame  := Build_Frame_Commands (Snap, Width, Height, LH);
         Assert (Close.Visible, "the paste-conflict dialog hosts a close button");
         Assert
           (Has_Close_Button_Node (Frame, Close),
            "the open paste-conflict dialog emits a close-button accessibility node");
         Assert
           (Files.Rendering.Hit.Dialog_Hit_At (Frame, Dialog.Replace_X + Dialog.Replace_Width / 2,
              Dialog.Button_Y + Dialog.Button_Height / 2).Kind = Dialog_Hit_Replace,
            "the replace button is hit-testable at its center");
         Assert
           (Dialog.Button_Height = Guikit.Layout.Button_Height (LH)
            and then Dialog.Replace_X + Dialog.Replace_Width < Dialog.Skip_X
            and then Dialog.Skip_X + Dialog.Skip_Width < Dialog.Rename_X
            and then Dialog.Rename_X + Dialog.Rename_Width < Dialog.Cancel_X
            and then Dialog.Cancel_X + Dialog.Cancel_Width < Dialog.X + Dialog.Width,
            "the conflict dialog's buttons are the standard height, side by side inside it");
      end;
   end Test_Dialog_Overlays_Expose_Close_Button;

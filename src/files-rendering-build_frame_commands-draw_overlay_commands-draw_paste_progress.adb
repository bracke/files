separate (Files.Rendering.Build_Frame_Commands.Draw_Overlay_Commands)
   --  The paste-progress panel.
   procedure Draw_Paste_Progress (Progress : Paste_Progress_Snapshot) is
   begin
      declare
         Panel  : constant Paste_Progress_Layout :=
           Calculate_Paste_Progress_Layout (Layout, Line_Height);
         Verb_Key : constant String :=
           (if Length (Progress.Operation_Label) > 0
            then To_String (Progress.Operation_Label)
            elsif Progress.Moving then "dialog.paste_progress.moving"
            else "dialog.paste_progress.copying");
         Count_Line : constant UString :=
           --  Paused with others waiting, the line has room for no verb; the name
           --  below and the panel's title say what goes on.
           ((if Progress.Paused and then Progress.Waiting > 0 then Null_Unbounded_String
             else Localized (Verb_Key) & To_Unbounded_String (" "))
           & To_Unbounded_String (Grouped_Integer_Text (Long_Long_Integer (Progress.Done)))
           & To_Unbounded_String (" ")
           & Localized ("dialog.paste_progress.of")
           & To_Unbounded_String (" ")
           & To_Unbounded_String (Grouped_Integer_Text (Long_Long_Integer (Progress.Total)))
           & (if Progress.Paused then To_Unbounded_String (" - ") & Localized ("dialog.paste_progress.paused")
              else Null_Unbounded_String)
           & (if Progress.Waiting > 0
              then To_Unbounded_String (" - ") & Localized ("dialog.paste_progress.waiting") & To_Unbounded_String (" ")
                & To_Unbounded_String (Grouped_Integer_Text (Long_Long_Integer (Progress.Waiting)))
              else Null_Unbounded_String));
      begin
         --  Progress owns pointer, keyboard, and text input until completion
         --  or cancellation.  Match that blocking behavior visually and in
         --  the accessibility tree instead of leaving inactive controls
         --  apparently available behind the panel.
         Draw_Modal_Chrome
           (Panel.X, Panel.Y, Panel.Width, Panel.Height, Role_Dialog,
            (if Length (Progress.Operation_Label) > 0 then Localized (Verb_Key)
             else Localized ("dialog.paste_progress.title")),
            Backdrop => True);

         --  "Copying/Moving N of M" plus the current item name.
         Draw_Dialog_Message
           (Panel.Message_X, Panel.Message_Y, Panel.Message_Width, Panel.Message_Height,
            Count_Line, Progress.Name, Muted_Text_Color);

         --  Progress bar: track + fill proportional to Done/Total, top border.
         Guikit.Widgets.Draw_Meter
           (Result.Overlay_Rectangles, Layout.Width, Layout.Height,
            Panel.Bar_X, Panel.Bar_Y, Panel.Bar_Width, Panel.Bar_Height,
            Long_Long_Integer (Progress.Done),
            Long_Long_Integer (Progress.Total));
         Add_Overlay_Rect (Panel.Bar_X, Panel.Bar_Y, Panel.Bar_Width, 1, Border_Color);

         Add_Text_Button
           (Panel.Pause_X, Panel.Cancel_Y, Panel.Pause_Width, Panel.Cancel_Height,
            (if Progress.Paused then "dialog.paste_progress.button.resume" else "dialog.paste_progress.button.pause"));
         Add_Dialog_Hit
           (Dialog_Hit_Progress_Pause, Panel.Pause_X, Panel.Cancel_Y, Panel.Pause_Width, Panel.Cancel_Height);

         Add_Text_Button
           (Panel.Cancel_X, Panel.Cancel_Y, Panel.Cancel_Width, Panel.Cancel_Height,
            "dialog.paste_progress.button.cancel");
         Add_Dialog_Hit
           (Dialog_Hit_Progress_Cancel,
            Panel.Cancel_X, Panel.Cancel_Y,
            Panel.Cancel_Width, Panel.Cancel_Height);
      end;
   end Draw_Paste_Progress;

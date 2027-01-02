separate (Files.Rendering.Build_Frame_Commands.Draw_Overlay_Commands)
   --  The paste-progress panel.
   procedure Draw_Paste_Progress (Progress : Paste_Progress_Snapshot) is
   begin
      declare
         Panel  : constant Paste_Progress_Layout :=
           Calculate_Paste_Progress_Layout
             (Layout, Line_Height, Amounts => Length (Progress.Operation_Label) = 0);
         Verb_Key : constant String :=
           (if Length (Progress.Operation_Label) > 0
            then To_String (Progress.Operation_Label)
            elsif Progress.Moving then "dialog.paste_progress.moving"
            elsif Progress.Checked then "dialog.paste_progress.checking"
            else "dialog.paste_progress.copying");
         By_Bytes : constant Boolean := Progress.Bytes_Total > 0;

         --  A time of days says nothing.
         Left_Seconds : constant Long_Long_Integer :=
           (if Progress.Bytes_A_Second = 0 or else not By_Bytes or else Progress.Paused then 0
            else (Progress.Bytes_Total - Progress.Copied) / Progress.Bytes_A_Second);
         Time_Left    : constant UString :=
           (if Left_Seconds in 1 .. 359_999
            then To_Unbounded_String
                   (" - " & Files.Localization.Text
                      ("dialog.paste_progress.left", "time",
                       Files.Rendering.Labels.Play_Time (Natural (Left_Seconds) * 1_000)))
            else Null_Unbounded_String);

         --  The line has room for two of these: with others waiting, a paused
         --  one leaves out its verb (the name below and the panel's title say
         --  what goes on), and the time left stands in the place of the speed.
         Count_Line : constant UString :=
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
              else Time_Left));

         --  How much of a paste's bytes is copied, and how fast, as far as
         --  each is known.
         function Amounts return UString is
           (if Progress.Copied = 0 then Null_Unbounded_String
            else To_Unbounded_String
                   (if By_Bytes
                    then Files.Localization.Joined
                           ("dialog.paste_progress.amount", Size_Text (Progress.Copied),
                            Size_Text (Progress.Bytes_Total))
                    else Size_Text (Progress.Copied))
              & (if Progress.Waiting > 0 and then Length (Time_Left) > 0 then Time_Left
                 elsif Progress.Bytes_A_Second > 0 and then not Progress.Paused
                 then To_Unbounded_String
                        (" - " & Files.Localization.Text
                           ("dialog.paste_progress.speed", "size", Size_Text (Progress.Bytes_A_Second)))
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
         if Panel.Message_Height >= 3 * Line_Height then
            Add_Overlay_Text
              (Panel.Message_X, Panel.Message_Y + 2 * Line_Height, Panel.Message_Width, Line_Height,
               Amounts, Muted_Text_Color, Fit => True);
         end if;

         --  Progress bar: track + fill proportional to Done/Total, top border.
         Guikit.Widgets.Draw_Meter
           (Result.Overlay_Rectangles, Layout.Width, Layout.Height,
            Panel.Bar_X, Panel.Bar_Y, Panel.Bar_Width, Panel.Bar_Height,
            (if By_Bytes then Progress.Copied else Long_Long_Integer (Progress.Done)),
            (if By_Bytes then Progress.Bytes_Total else Long_Long_Integer (Progress.Total)));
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

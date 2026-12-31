separate (Files.Rendering.Build_Frame_Commands.Add_Icon)
   --  In large-icon view, draw the file extension as a small index tab in the
   --  icon's bottom-right corner, or at its thumbnail's right end (a
   --  prerendered bitmap on the overlay layer): as far down as the other tabs
   --  of its row, however flat the thumbnail. Only in large-icon view (where Use_Thumbnail is
   --  set); skipped for folders and extensionless names.
   procedure Add_Extension_Badge is
      Ext : constant String := Files.File_Types.Normalized_Extension_Of (To_String (Item.Name), Dotfiles => True);
   begin
      if Ext = ""
        or else not Use_Thumbnail
        or else Item.Kind = Files.Types.Directory_Item
      then
         return;
      end if;
      declare
         Text_H   : constant Natural := Natural'Max (1, Guikit.Layout.Saturating_Multiply (Line_Height, 3) / 4);
         Pad_Y    : constant Natural := Natural'Max (1, Line_Height / 8);
         Pad_X    : constant Natural := Pad_Y + 1;
         --  The extension whole (json, html, docx) while its tab is no
         --  wider than the icon, up to eight display cells; a longer one is
         --  cut to what fits, never below three. Cut at a character
         --  boundary: a byte slice split a multibyte extension (.док) into
         --  invalid UTF-8.
         function Fitting return String is
         begin
            for Units in reverse 4 .. 8 loop
               declare
                  Try : constant String := Guikit.Utf8.Prefix_By_Units (Ext, Units);
               begin
                  if Guikit.Layout.Saturating_Add
                       (Files.Extension_Labels.Label_For (Try, Text_H, Snapshot.Theme_Palette).Width, 2 * Pad_X)
                    <= Draw_Size
                  then
                     return Try;
                  end if;
               end;
            end loop;
            return Guikit.Utf8.Prefix_By_Units (Ext, 3);
         end Fitting;

         Shown    : constant String := Fitting;
         Lbl      : constant Files.Extension_Labels.Label :=
           Files.Extension_Labels.Label_For (Shown, Text_H, Snapshot.Theme_Palette);
         Band_W   : constant Natural := Guikit.Layout.Saturating_Add (Lbl.Width, 2 * Pad_X);
         Band_H   : constant Natural := Guikit.Layout.Saturating_Add (Lbl.Height, 2 * Pad_Y);
         Overhang : constant Natural := Band_W / 3;
         Main_Right : constant Natural :=
           Natural'Min
             (Layout.Width, Guikit.Layout.Saturating_Add (Layout.Main_X, Layout.Main_Width));
         Main_Bottom : constant Natural :=
           Natural'Min
             (Layout.Height, Guikit.Layout.Saturating_Add (Layout.Main_Y, Layout.Main_Height));
      begin
         if Lbl.Width > 0
           and then Band_W <= Layout.Main_Width
           and then Band_H <= Layout.Main_Height
         then
            declare
               Raw_X : constant Natural :=
                 Guikit.Layout.Saturating_Add
                   (Picture_X,
                    (if Picture_W + Overhang > Band_W
                     then Picture_W + Overhang - Band_W
                     else 0));
               Raw_Y : constant Natural :=
                 Guikit.Layout.Saturating_Add
                   (Y, (if Draw_Size > Band_H then Draw_Size - Band_H else 0));
               Band_X : constant Natural :=
                 Natural'Max
                   (Layout.Main_X, Natural'Min (Raw_X, Main_Right - Band_W));
               --  In the row cut off at the view's end it stays at its icon,
               --  and is cut off with it.
               Cut    : constant Boolean := Triangles_To < Natural'Last;
               Band_Y : constant Natural :=
                 (if Cut then Raw_Y
                  else Natural'Max (Layout.Main_Y, Natural'Min (Raw_Y, Main_Bottom - Band_H)));
               Text_X : constant Natural := Guikit.Layout.Saturating_Add (Band_X, Pad_X);
               Text_Y : constant Natural := Guikit.Layout.Saturating_Add (Band_Y, Pad_Y);
            begin
               if Text_Y >= Triangles_To then
                  return;
               end if;
            --  A small index tab at the icon's bottom-right in the window's
            --  own ground colour, its letters in the text colour: it reads as
            --  a label on the icon, where a tab in the text colour was the
            --  brightest thing in the list. Drawn on the overlay layer so it
            --  sits on top of the opaque icon. It may overhang the icon, but
            --  is clamped to the main viewport so a compact last column
            --  cannot leak into the info or bottom pane.
               Add_Overlay_Rect
                 (Band_X, Band_Y, Band_W, Natural'Min (Band_H, Triangles_To - Band_Y), Canvas_Color);
               Result.Icons.Append
                 (Icon_Command'
                    (X                => Text_X,
                     Y                => Text_Y,
                     Size             => Lbl.Width,
                     Icon_Id          => To_Unbounded_String ("extlabel:" & Shown),
                     Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
                     Thumbnail_Width  => Lbl.Width,
                     Thumbnail_Height => Lbl.Height,
                     Thumbnail_Pixels => Lbl.Pixels,
                     Overlay          => True,
                     Draw_Width       => Lbl.Width,
                     Draw_Height      => Lbl.Height,
                     others           => <>));
               --  For Hide_Covered_Badges, should a menu open over it.
               Badges.Append
                 (Badge_Place'
                    (Rect => Positive (Result.Overlay_Rectangles.Length), Icon => Positive (Result.Icons.Length)));
            end;
         end if;
      end;
   end Add_Extension_Badge;

with Ada.Streams;
with Guikit.Code_Highlight;
with Guikit.Draw;
with Guikit.Fonts;
with Guikit.Text;
with Guikit.Utf8;
with System.Address_To_Access_Conversions;

separate (Files.File_System.Thumbnails)
   --  A text file's thumbnail: its first lines, drawn in the default
   --  (monospace) font, dark on a white page three quarters as wide as it
   --  is tall, as a file manager shows a page of text, and coloured as the
   --  source its name says it is, as Quick Look colours it
   --  (Guikit.Code_Highlight). Refused (False) for
   --  what is not text: a NUL or another control byte but tab, form feed and
   --  the line ends, or bytes that are not UTF-8 (a sequence the read cut in
   --  two at its end aside), or nothing to show.
   function Try_Write_Text_Page
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is
      package CH renames Guikit.Code_Highlight;
      use type Guikit.Draw.Render_Color;
      use type Guikit.Draw.Text_Render_Status;

      Max_Read : constant := 4_096;
      --  Drawn twice as large as it is kept, and reduced smoothly as it is
      --  written: letters this small keep their shapes so, where drawn at
      --  their size they were cut to whole pixels. Kept at Size, as every
      --  listed file's thumbnail is held in memory.
      Page_H   : constant Positive := 2 * Size;
      Page_W   : constant Positive := Positive'Max (1, Page_H * 3 / 4);
      Margin   : constant Positive := Positive'Max (2, Page_H / 24);
      Text_H   : constant Positive := Positive'Max (6, Page_H / 17);
      Line_H   : constant Positive := Text_H + Positive'Max (1, Text_H / 4);
      Cell_W   : constant Positive := Positive'Max (1, Text_H * 3 / 5);
      Paper    : constant Interfaces.Unsigned_8 := 250;
      Edge     : constant Interfaces.Unsigned_8 := 200;
      Ink      : constant Interfaces.Unsigned_8 := 40;

      Atlas_Side : constant := 512;
      type Atlas_Bytes_Array is array (Positive range 1 .. Atlas_Side * Atlas_Side) of Interfaces.Unsigned_8;
      package Atlas_Conversions is new System.Address_To_Access_Conversions (Atlas_Bytes_Array);

      --  The file's first bytes, at most Max_Read.
      function Head return String is
         File   : Stream_IO.File_Type;
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Max_Read);
         Last   : Ada.Streams.Stream_Element_Offset;
      begin
         Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Source_Path);
         Stream_IO.Read (File, Buffer, Last);
         Stream_IO.Close (File);
         return Result : String (1 .. Natural (Last)) do
            for Index in Result'Range loop
               Result (Index) := Character'Val (Buffer (Ada.Streams.Stream_Element_Offset (Index)));
            end loop;
         end return;
      exception
         when others =>
            if Stream_IO.Is_Open (File) then
               Stream_IO.Close (File);
            end if;
            raise;
      end Head;

      --  Bytes up to the last whole UTF-8 sequence: a read cut in the middle
      --  of a character drops its first bytes.
      function Whole (Bytes : String) return String is
         Last : Natural := Bytes'Last;
      begin
         for Back in 0 .. 3 loop
            exit when Bytes'Last - Back < Bytes'First;
            declare
               Code : constant Natural := Character'Pos (Bytes (Bytes'Last - Back));
            begin
               if Code < 16#80# then
                  exit;
               elsif Code >= 16#C0# then
                  --  A lead byte: its sequence is whole when the bytes after it make it so.
                  declare
                     Needed : constant Natural :=
                       (if Code >= 16#F0# then 4 elsif Code >= 16#E0# then 3 else 2);
                  begin
                     if Back + 1 < Needed then
                        Last := Bytes'Last - Back - 1;
                     end if;
                  end;
                  exit;
               end if;
            end;
         end loop;
         return Bytes (Bytes'First .. Last);
      end Whole;

      --  Quick Look's colours (Guikit.Text_Preview), of the light theme as
      --  the page is white whatever the theme.
      function Color_Of (Kind : CH.Token_Kind) return Guikit.Draw.Render_Color is
        (case Kind is
            when CH.Plain        => Guikit.Draw.Text_Color,
            when CH.Keyword      => Guikit.Draw.Accent_Blue_Color,
            when CH.Comment      => Guikit.Draw.Muted_Text_Color,
            when CH.Text_Literal => Guikit.Draw.Accent_Green_Color,
            when CH.Number       => Guikit.Draw.Accent_Orange_Color,
            when CH.Tag          => Guikit.Draw.Accent_Purple_Color,
            when CH.Failure      => Guikit.Draw.Error_Text_Color,
            when CH.Caution      => Guikit.Draw.Accent_Gold_Color);

      type Page_Color is array (0 .. 2) of Interfaces.Unsigned_8;

      function Ink_Of (Color : Guikit.Draw.Render_Color) return Page_Color is
         Light : constant Guikit.Draw.Palette_Color := Guikit.Draw.Color_For (Color, Guikit.Draw.Theme_Light);
      begin
         return
           (if Color = Guikit.Draw.Text_Color then [Ink, Ink, Ink]
            else [Interfaces.Unsigned_8 (Light.R * 255.0),
                  Interfaces.Unsigned_8 (Light.G * 255.0),
                  Interfaces.Unsigned_8 (Light.B * 255.0)]);
      end Ink_Of;

      Text : constant String := Whole (Head);

      --  The last byte of the first line, which may name an interpreter.
      function First_Line_End return Natural is
      begin
         for Index in Text'Range loop
            if Text (Index) in ASCII.LF | ASCII.CR then
               return Index - 1;
            end if;
         end loop;
         return Text'Last;
      end First_Line_End;
   begin
      if Text = "" or else Size < 32 or else not Guikit.Utf8.Is_Valid (Text) then
         return False;
      end if;
      for C of Text loop
         if Character'Pos (C) < 32 and then C not in ASCII.HT | ASCII.LF | ASCII.CR | ASCII.FF then
            return False;
         end if;
      end loop;

      declare
         Columns  : constant Positive := Positive'Max (1, (Page_W - 2 * Margin) / Cell_W);
         Rows     : constant Positive := Positive'Max (1, (Page_H - 2 * Margin) / Line_H);
         Commands : Guikit.Draw.Text_Command_Vectors.Vector;
         Empty    : Guikit.Draw.Text_Command_Vectors.Vector;
         Line     : Unbounded_String;
         Width    : Natural := 0;
         Row      : Natural := 0;
         Inked    : Boolean := False;

         --  What the lines above leave open (a block comment).
         State    : CH.Line_State := CH.Normal;
         Lang     : constant CH.Language :=
           CH.Language_Of (Source_Path, Text (Text'First .. First_Line_End));

         --  One run of the line in its kind's colour, at the cell it starts
         --  in and cut to the page.
         procedure Add_Run (First, Last : Positive; Kind : CH.Token_Kind) is
            Whole_Line : constant String := To_String (Line);
            Start      : constant Natural := Guikit.Utf8.Display_Units (Whole_Line (1 .. First - 1));
            Shown      : constant String :=
              (if Start >= Columns then ""
               else Guikit.Utf8.Prefix_By_Units (Whole_Line (First .. Last), Columns - Start));
         begin
            if (for some C of Shown => C /= ' ') then
               Commands.Append
                 (Guikit.Draw.Text_Command'
                    (X      => Margin + Start * Cell_W,
                     Y      => Margin + Row * Line_H,
                     Width  => Page_W - 2 * Margin - Start * Cell_W,
                     Height => Text_H,
                     Text   => To_Unbounded_String (Shown),
                     Color  => Color_Of (Kind),
                     others => <>));
            end if;
         end Add_Run;

         procedure End_Line is
         begin
            if Row < Rows then
               CH.Classify_Line (Lang, To_String (Line), State, Add_Run'Access);
            end if;
            Row := Row + 1;
            Line := Null_Unbounded_String;
            Width := 0;
         end End_Line;
      begin
         for C of Text loop
            exit when Row >= Rows;
            case C is
               when ASCII.LF | ASCII.FF =>
                  End_Line;
               when ASCII.CR =>
                  null;
               when ASCII.HT =>
                  for Space in 1 .. 4 - Width mod 4 loop
                     Append (Line, ' ');
                     Width := Width + 1;
                  end loop;
               when others =>
                  --  The whole line, cut only as it is drawn: what lies
                  --  past the page's edge may open or close a comment.
                  Append (Line, C);
                  if Character'Pos (C) not in 16#80# .. 16#BF# then
                     Width := Width + 1;
                  end if;
            end case;
         end loop;
         End_Line;
         if Commands.Is_Empty then
            return False;
         end if;

         declare
            Pixels : Files.Types.Byte_Vectors.Vector;
            R      : Guikit.Text.Renderer;
            Font   : constant String :=
              Guikit.Fonts.Default_Font_Path
                (Override => Files.Environment.Value ("FILES_FONT_PATH"));
            Status : Guikit.Draw.Text_Render_Status;
            Result : Guikit.Draw.Text_Render_Result;

            procedure Put (X, Y : Natural; Value : Page_Color) is
               At_Red : constant Positive := Pixels.First_Index + (Y * Page_W + X) * 4;
            begin
               for Channel in Value'Range loop
                  Pixels.Replace_Element (At_Red + Channel, Value (Channel));
               end loop;
            end Put;
         begin
            if Font = "" then
               return False;
            end if;
            Text_Pages.Seize;
            begin
               Status :=
                 Guikit.Text.Initialize
                   (R               => R,
                    Font_Path       => Font,
                    Fallback_Paths  => Guikit.Text.Font_Path_Vectors.Empty_Vector,
                    Pixel_Size      => Text_H,
                    Cell_Width      => Cell_W,
                    Cell_Height     => Text_H,
                    Atlas_Width     => Atlas_Side,
                    Atlas_Height    => Atlas_Side,
                    Record_Coverage => False);
               if Status = Guikit.Draw.Text_Render_Success then
                  Result := Guikit.Text.Build_Glyphs (R, Commands, Empty);
               end if;
               Text_Pages.Release;
            exception
               when others =>
                  Text_Pages.Release;
                  raise;
            end;
            if Status /= Guikit.Draw.Text_Render_Success
              or else Result.Status /= Guikit.Draw.Text_Render_Success
              or else Result.Atlas_Pixels = System.Null_Address
              or else Result.Atlas_Width = 0
              or else Result.Atlas_Height = 0
              or else Result.Atlas_Bytes = 0
              or else Result.Atlas_Bytes > Atlas_Side * Atlas_Side
              or else Result.Atlas_Width > Result.Atlas_Bytes / Result.Atlas_Height
            then
               return False;
            end if;

            Pixels := Files.Types.Byte_Vectors.To_Vector (Paper, Ada.Containers.Count_Type (Page_W * Page_H * 4));
            for Y in 0 .. Page_H - 1 loop
               for X in 0 .. Page_W - 1 loop
                  Pixels.Replace_Element (Pixels.First_Index + (Y * Page_W + X) * 4 + 3, 255);
                  if X < 2 or else Y < 2 or else X >= Page_W - 2 or else Y >= Page_H - 2 then
                     Put (X, Y, [Edge, Edge, Edge]);
                  end if;
               end loop;
            end loop;

            declare
               Atlas : constant Atlas_Conversions.Object_Pointer :=
                 Atlas_Conversions.To_Pointer (Result.Atlas_Pixels);
               AW    : constant Natural := Result.Atlas_Width;
            begin
               for G of Result.Glyphs loop
                  declare
                     SX0 : constant Natural :=
                       (if G.Atlas_W > 0 then G.Atlas_X else Natural (Float'Floor (G.U0 * Float (AW))));
                     SY0 : constant Natural :=
                       (if G.Atlas_W > 0 then G.Atlas_Y
                        else Natural (Float'Floor (G.V0 * Float (Result.Atlas_Height))));
                     GW  : constant Natural := Natural (Float'Rounding (Float'Max (0.0, G.Width)));
                     GH  : constant Natural := Natural (Float'Rounding (Float'Max (0.0, G.Height)));
                     DX0 : constant Integer := Integer (Float'Floor (G.X));
                     DY0 : constant Integer := Integer (Float'Floor (G.Y));
                     Pen : constant Page_Color := Ink_Of (G.Color);
                  begin
                     for GY in 0 .. GH - 1 loop
                        for GX in 0 .. GW - 1 loop
                           declare
                              DX    : constant Integer := DX0 + GX;
                              DY    : constant Integer := DY0 + GY;
                              A_Idx : constant Natural := (SY0 + GY) * AW + SX0 + GX + 1;
                           begin
                              if DX in 2 .. Page_W - 3 and then DY in 2 .. Page_H - 3
                                and then SX0 + GX < AW and then A_Idx <= Result.Atlas_Bytes
                              then
                                 declare
                                    Alpha : constant Natural := Natural (Atlas.all (A_Idx));
                                    Over  : constant Page_Color :=
                                      [for Channel in Page_Color'Range =>
                                         Interfaces.Unsigned_8
                                           ((Natural (Pen (Channel)) * Alpha
                                             + Natural (Paper) * (255 - Alpha) + 127) / 255)];
                                 begin
                                    if Alpha > 0 then
                                       Put (DX, DY, Over);
                                       Inked := True;
                                    end if;
                                 end;
                              end if;
                           end;
                        end loop;
                     end loop;
                  end;
               end loop;
            end;
            if not Inked then
               return False;
            end if;
            Write_Pixels_As_Ppm (Target_Path, Size, Pixels, Page_W, Page_H);
            return True;
         end;
      end;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Thumbnails");
         return False;
   end Try_Write_Text_Page;

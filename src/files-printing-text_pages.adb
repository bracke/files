with Files.Fonts;
with Files.IO.Capped_Files;
with Files.Text_Encoding;
with Guikit.Code_Highlight;
with Guikit.Draw;
with Guikit.Shared_Bytes;
with Guikit.Text;
with Guikit.Utf8;
with Interfaces;
with System;
with System.Address_To_Access_Conversions;

separate (Files.Printing)
--  Dark on white whatever the theme, in the light theme's colours, as a
--  thumbnail's page is. A head names the file and counts the pages. Text is
--  drawn a few rows at a time, so the glyphs of a page of Chinese, more
--  than one atlas holds, are all drawn.
procedure Text_Pages
  (Path    : String;
   Title   : String;
   Shape   : Page_Shape;
   Total   : Natural;
   Emit    : access function (Pixels : Stream_Element_Array) return Boolean;
   Pages   : out Natural;
   Outcome : out Print_Outcome)
is
   package CH renames Guikit.Code_Highlight;
   use type Files.IO.Capped_Files.Read_Status;
   use type Guikit.Draw.Text_Render_Status;
   use type System.Address;

   --  More than Most_Text_Pages full pages hold.
   Most_Bytes : constant := 64 * 1024 * 1024;

   Text_H  : constant Positive := Positive'Max (6, Shape.Dots / 8);
   Cell_W  : constant Positive := Positive'Max (1, Text_H * 3 / 5);
   Line_H  : constant Positive := Text_H + Positive'Max (1, Text_H / 4);
   Room_W  : constant Positive := Positive'Max (1, Shape.Width - 2 * Natural'Min (Shape.Margin, Shape.Width / 3));
   Room_H  : constant Positive := Positive'Max (1, Shape.Height - 2 * Natural'Min (Shape.Margin, Shape.Height / 3));
   Left    : constant Natural := (Shape.Width - Room_W) / 2;
   Top     : constant Natural := (Shape.Height - Room_H) / 2;
   Columns : constant Positive := Positive'Max (8, Room_W / Cell_W);

   --  The head and the rule under it take two rows.
   Head_Rows : constant := 2;
   Rows      : constant Positive := Positive'Max (1, Room_H / Line_H - Head_Rows);

   --  As many rows are drawn at once.
   Rows_At_Once : constant := 8;

   type Atlas_Array is array (0 .. Guikit.Draw.Max_Atlas_Bytes - 1) of Interfaces.Unsigned_8;
   package Atlas_Conversions is new System.Address_To_Access_Conversions (Atlas_Array);

   Drawing  : constant Boolean := Emit /= null;
   Renderer : Guikit.Text.Renderer;
   Page     : Byte_Access;
   Commands : Guikit.Draw.Text_Command_Vectors.Vector;
   Row      : Natural := 0;
   Begun    : Boolean := False;
   Stopped  : Boolean := False;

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

   --  Lay a color's channel over the page's dot, as much as Alpha says.
   procedure Blend (X, Y : Integer; Channel : Natural; Value, Alpha : Natural) is
   begin
      if X in 0 .. Shape.Width - 1 and then Y in 0 .. Shape.Height - 1 then
         declare
            At_Byte : constant Stream_Element_Offset :=
              Page'First + Stream_Element_Offset ((Y * Shape.Width + X) * 3 + Channel);
         begin
            Page (At_Byte) :=
              Stream_Element ((Value * Alpha + Natural (Page (At_Byte)) * (255 - Alpha) + 127) / 255);
         end;
      end if;
   end Blend;

   procedure Draw_Glyphs (Result : Guikit.Draw.Text_Render_Result) is
      Atlas : constant Atlas_Conversions.Object_Pointer := Atlas_Conversions.To_Pointer (Result.Atlas_Pixels);
      Known : constant Natural := Natural'Min (Result.Atlas_Bytes, Atlas_Array'Length);
   begin
      for Glyph of Result.Glyphs loop
         declare
            Pen   : constant Guikit.Draw.Palette_Color :=
              Guikit.Draw.Color_For (Glyph.Color, Guikit.Draw.Theme_Light);
            Color : constant array (0 .. 2) of Natural :=
              [Natural (Pen.R * 255.0), Natural (Pen.G * 255.0), Natural (Pen.B * 255.0)];
            Wide  : constant Natural :=
              Natural'Min (Glyph.Atlas_W, Natural (Float'Rounding (Float'Max (0.0, Glyph.Width))));
            High  : constant Natural :=
              Natural'Min (Glyph.Atlas_H, Natural (Float'Rounding (Float'Max (0.0, Glyph.Height))));
            X0    : constant Integer := Integer (Float'Floor (Glyph.X));
            Y0    : constant Integer := Integer (Float'Floor (Glyph.Y));
         begin
            for Y in 0 .. High - 1 loop
               for X in 0 .. Wide - 1 loop
                  declare
                     From  : constant Natural := (Glyph.Atlas_Y + Y) * Result.Atlas_Width + Glyph.Atlas_X + X;
                     Alpha : constant Natural := (if From < Known then Natural (Atlas (From)) else 0);
                  begin
                     if Alpha > 0 then
                        for Channel in Color'Range loop
                           Blend (X0 + X, Y0 + Y, Channel, Color (Channel), Alpha);
                        end loop;
                     end if;
                  end;
               end loop;
            end loop;
         end;
      end loop;
   end Draw_Glyphs;

   --  The emoji: pictures, of which only the first of a kind carries one.
   procedure Draw_Pictures (Icons : Guikit.Draw.Icon_Command_Vectors.Vector) is
      function Picture_Of (Icon : Guikit.Draw.Icon_Command) return Guikit.Shared_Bytes.Bytes is
      begin
         for Other of Icons loop
            if Other.Shared_Tile_Id = Icon.Shared_Tile_Id
              and then not Guikit.Shared_Bytes.Is_Empty (Other.Thumbnail_Pixels)
            then
               return Other.Thumbnail_Pixels;
            end if;
         end loop;
         return Guikit.Shared_Bytes.Empty;
      end Picture_Of;
   begin
      for Icon of Icons loop
         declare
            Picture : constant Guikit.Shared_Bytes.Bytes := Picture_Of (Icon);
            From    : Natural := 0;
         begin
            if Guikit.Shared_Bytes.Length (Picture) >= Icon.Thumbnail_Width * Icon.Thumbnail_Height * 4 then
               for Y in 0 .. Icon.Thumbnail_Height - 1 loop
                  for X in 0 .. Icon.Thumbnail_Width - 1 loop
                     for Channel in 0 .. 2 loop
                        Blend (Icon.X + X, Icon.Y + Y, Channel,
                               Natural (Guikit.Shared_Bytes.Element (Picture, From + Channel + 1)),
                               Natural (Guikit.Shared_Bytes.Element (Picture, From + 4)));
                     end loop;
                     From := From + 4;
                  end loop;
               end loop;
            end if;
         end;
      end loop;
   end Draw_Pictures;

   --  Draw what Commands hold.
   procedure Draw_Rows is
   begin
      if not Commands.Is_Empty then
         declare
            Result : constant Guikit.Draw.Text_Render_Result :=
              Guikit.Text.Build_Glyphs (Renderer, Commands, Guikit.Draw.Text_Command_Vectors.Empty_Vector);
         begin
            if Result.Status /= Guikit.Draw.Text_Render_Success or else Result.Atlas_Pixels = System.Null_Address then
               Outcome := Print_Refused;
               Stopped := True;
            else
               Draw_Glyphs (Result);
               Draw_Pictures (Result.Colour_Icons);
            end if;
         end;
         Commands.Clear;
      end if;
   end Draw_Rows;

   --  Text at a cell of a row of the page, its head's rows counted.
   procedure Add (Column, On_Row : Natural; Text : String; Color : Guikit.Draw.Render_Color) is
   begin
      if Drawing and then (for some C of Text => C /= ' ') then
         Commands.Append
           (Guikit.Draw.Text_Command'
              (X      => Left + Column * Cell_W,
               Y      => Top + On_Row * Line_H,
               Width  => Natural'Max (Cell_W, Room_W - Natural'Min (Room_W, Column * Cell_W)),
               Height => Text_H,
               Text   => To_Unbounded_String (Text),
               Color  => Color,
               others => <>));
      end if;
   end Add;

   procedure Begin_Page is
      Count : constant String := Digits_Of (Pages + 1) & "/" & Digits_Of (Total);
   begin
      Pages := Pages + 1;
      Row := 0;
      Begun := True;
      if Pages > Most_Text_Pages then
         Outcome := Print_Too_Long;
         Stopped := True;
      elsif Drawing then
         Page.all := [others => White];
         Add (0, 0, Guikit.Utf8.Fit_With_Ellipsis (Title, Natural'Max (1, Columns - Count'Length - 2)),
              Guikit.Draw.Muted_Text_Color);
         Add (Columns - Count'Length, 0, Count, Guikit.Draw.Muted_Text_Color);
         for Y in 0 .. Shape.Dots / 200 loop
            for X in Left .. Left + Room_W - 1 loop
               for Channel in 0 .. 2 loop
                  Blend (X, Top + Line_H + Line_H / 4 + Y, Channel, 170, 255);
               end loop;
            end loop;
         end loop;
      end if;
   end Begin_Page;

   procedure End_Page is
   begin
      if Begun and then not Stopped and then Drawing then
         Draw_Rows;
         if not Stopped and then not Emit (Page.all) then
            Outcome := Print_Refused;
            Stopped := True;
         end if;
      end if;
      Begun := False;
   end End_Page;

   --  A row is wanted: on a new page when this one is full.
   procedure Need_Row is
   begin
      if Begun and then Row >= Rows then
         End_Page;
      end if;
      if not Begun and then not Stopped then
         Begin_Page;
      end if;
   end Need_Row;

   procedure End_Row is
   begin
      Row := Row + 1;
      if Drawing and then Row mod Rows_At_Once = 0 and then not Stopped then
         Draw_Rows;
      end if;
   end End_Row;

   --  The end of the row of Line that starts at First: at most Columns
   --  cells, broken after a blank when there is one past its middle.
   function Row_End (Line : String; First : Positive) return Positive is
      Ahead : constant String :=
        Files.Text_Encoding.Trim_To_Character (Line (First .. Natural'Min (Line'Last, First + Columns * 8 - 1)));
      Fits  : constant String := Guikit.Utf8.Prefix_By_Units (Ahead, Columns);
      Last  : constant Natural := (if Fits = "" then First + Ahead'Length - 1 else First + Fits'Length - 1);
   begin
      if Last >= Line'Last then
         return Line'Last;
      end if;
      for Back in reverse First + Fits'Length / 2 .. Last loop
         if Line (Back) = ' ' then
            return Back;
         end if;
      end loop;
      return Natural'Max (First, Last);
   end Row_End;

   State : CH.Line_State := CH.Normal;

   --  One line of the file, over as many rows as it needs.
   procedure Put_Line (Lang : CH.Language; Line : String) is
      Last   : Natural := 0;
      Column : Natural := 0;

      --  A run of one colour, cut where the rows end.
      procedure Put_Run (First, Up_To : Positive; Kind : CH.Token_Kind) is
         Next : Positive := First;
      begin
         while Next <= Up_To and then not Stopped loop
            if Next > Last then
               End_Row;
               Need_Row;
               Last := Row_End (Line, Next);
               Column := 0;
            end if;
            declare
               Piece : constant String := Line (Next .. Natural'Min (Up_To, Last));
            begin
               if not Stopped then
                  Add (Column, Head_Rows + Row, Piece, Color_Of (Kind));
               end if;
               Column := Column + Guikit.Utf8.Display_Units (Piece);
               Next := Piece'Last + 1;
            end;
         end loop;
      end Put_Run;
   begin
      Need_Row;
      if Stopped or else Line = "" then
         --  Nothing to colour, but a comment may go on over it.
         if Drawing then
            CH.Classify_Line (Lang, Line, State, Put_Run'Access);
         end if;
      elsif Drawing then
         Last := Row_End (Line, Line'First);
         CH.Classify_Line (Lang, Line, State, Put_Run'Access);
      else
         Last := Row_End (Line, Line'First);
         Put_Run (Line'First, Line'Last, CH.Plain);
      end if;
      End_Row;
   end Put_Line;

   --  A line as it is drawn: tabs to every fourth column, no other control.
   function Expanded (Raw : String) return String is
      Result : Unbounded_String;
      Width  : Natural := 0;
   begin
      if (for all C of Raw => C >= ' ') then
         return Raw;
      end if;
      for C of Raw loop
         if C = ASCII.HT then
            Append (Result, [1 .. 4 - Width mod 4 => ' ']);
            Width := Width + 4 - Width mod 4;
         elsif C >= ' ' then
            Append (Result, C);
            if not Files.Text_Encoding.Is_Continuation_Byte (C) then
               Width := Width + 1;
            end if;
         end if;
      end loop;
      return To_String (Result);
   end Expanded;

   procedure Put_Text (Text : String) is
      First : Positive := Text'First;
      Lang  : CH.Language := CH.Plain_Text;
      Known : Boolean := False;

      --  The line up to Last; a form feed ends it and its page.
      procedure End_At (Last : Natural) is
         Line : constant String := Expanded (Text (First .. Last));
      begin
         if not Known then
            Lang := CH.Language_Of (Path, Line);
            Known := True;
         end if;
         Put_Line (Lang, Line);
         First := Last + 2;
      end End_At;
   begin
      for Index in Text'Range loop
         exit when Stopped;
         case Text (Index) is
            when ASCII.LF =>
               if Index > Text'First and then Text (Index - 1) = ASCII.CR then
                  --  Ended by its carriage return.
                  First := Index + 1;
               else
                  End_At (Index - 1);
               end if;
            when ASCII.CR =>
               End_At (Index - 1);
            when ASCII.FF =>
               if Index > First then
                  End_At (Index - 1);
               else
                  First := Index + 1;
               end if;
               End_Page;
            when others =>
               null;
         end case;
      end loop;
      if First <= Text'Last and then not Stopped then
         End_At (Text'Last);
      end if;
      End_Page;
   end Put_Text;

   procedure Load_Fonts is
      Fallbacks : Guikit.Text.Font_Path_Vectors.Vector;
   begin
      for Font of Files.Fonts.Fallback_Font_Paths loop
         Fallbacks.Append (To_String (Font));
      end loop;
      if Guikit.Text.Initialize
        (R               => Renderer,
         Font_Path       => Files.Fonts.Default_Font_Path,
         Fallback_Paths  => Fallbacks,
         Pixel_Size      => Text_H,
         Cell_Width      => Cell_W,
         Cell_Height     => Text_H,
         Record_Coverage => False) = Guikit.Draw.Text_Render_Success
      then
         Guikit.Text.Set_Image_Decoder
           (Renderer, Files.Fonts.Colour_Glyph_Image_Extent'Access, Files.Fonts.Decode_Colour_Glyph_Image'Access);
         Page := new Stream_Element_Array (1 .. Stream_Element_Offset (Shape.Width * Shape.Height * 3));
      else
         Outcome := Print_Refused;
         Stopped := True;
      end if;
   end Load_Fonts;

   Status : Files.IO.Capped_Files.Read_Status;
   Raw    : constant String :=
     Files.IO.Capped_Files.Read_Capped (Path, Most_Bytes, Files.IO.Capped_Files.Follow_Links, Status);
begin
   Pages := 0;
   if Status /= Files.IO.Capped_Files.Read_Complete then
      Outcome :=
        (if Status = Files.IO.Capped_Files.Read_Too_Large then Print_Too_Long else Print_Unreadable);
      return;
   end if;
   declare
      Text : constant String := Files.Text_Encoding.Searchable_Text (Raw, Complete => True);
   begin
      if Text = "" or else Files.Text_Encoding.Looks_Binary (Text) then
         Outcome := Print_Unreadable;
         return;
      end if;
      Outcome := Print_Accepted;
      if Drawing then
         Load_Fonts;
      end if;
      Put_Text (Text);
   end;
   Free (Page);
exception
   when others =>
      Free (Page);
      raise;
end Text_Pages;

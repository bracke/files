with Files.Diagnostics;
with Ada.Containers;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Real_Time;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;
with System;
with System.Address_To_Access_Conversions;

with Files.Fonts;
with Guikit.Text;

package body Files.Extension_Labels is

   use type System.Address;
   use type Interfaces.Unsigned_8;
   use type Guikit.Draw.Text_Render_Status;

   --  The renderer's atlas cap; the atlas is a single-channel (R8) alpha
   --  buffer, so one byte per pixel.
   Max_Atlas_Bytes : constant := Guikit.Draw.Max_Atlas_Bytes;
   type Atlas_Bytes_Array is array (Positive range 1 .. Max_Atlas_Bytes) of Interfaces.Unsigned_8;
   package Atlas_Conversions is new System.Address_To_Access_Conversions (Atlas_Bytes_Array);

   package Label_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Label,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  Bound the cache so browsing directories full of arbitrary distinct
   --  suffixes (hex hashes, numbered .0001 parts) cannot grow it without limit --
   --  each entry holds a rasterized alpha bitmap. Real use (a few dozen
   --  extensions x three themes) stays well under this; only the pathological
   --  case reaches it, and then re-rasterizes on demand after a reset.
   Max_Cached_Labels : constant := 512;

   Cache          : Label_Maps.Map;

   --  A small renderer per height, the least recently used one reloaded for
   --  a new height, so windows at different zooms do not reload the fonts
   --  every time one of them meets a label the other's height has not made.
   type Height_Renderer is limited record
      R      : Guikit.Text.Renderer;
      Height : Natural := 0;
      Used   : Natural := 0;
   end record;
   Pool    : array (1 .. 3) of Height_Renderer;
   Uses    : Natural := 0;
   --  The renderer Ensure_Renderer last settled on.
   Current : Positive := Pool'First;
   --  Height whose initialization last failed, and when. Retrying it for
   --  every label drawn reloaded and parsed each fallback font from disk per
   --  call; it is tried again after a pause (a font installed meanwhile, a
   --  disk that was not ready), as the windows retry their own text.
   Failed_Height  : Natural := 0;
   Failed_At      : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   Retry_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (5);

   --  Labels failed with an exception (Failures).
   Failed_Labels : Natural := 0;

   function Failures return Natural is (Failed_Labels);

   procedure Note_Failure is
   begin
      Failed_Labels := (if Failed_Labels = Natural'Last then Failed_Labels else Failed_Labels + 1);
   end Note_Failure;

   function Theme_Tag (Theme : Guikit.Draw.Theme_Kind) return String is
     (case Theme is
         when Guikit.Draw.Theme_Dark          => "d",
         when Guikit.Draw.Theme_Light          => "l",
         when Guikit.Draw.Theme_High_Contrast => "h");

   function To_Byte (Channel : Float) return Interfaces.Unsigned_8 is
     (Interfaces.Unsigned_8 (Natural'Min (255, Natural (Float'Max (0.0, Channel) * 255.0))));

   --  Settle Current on a renderer loaded at Height, reloading the least
   --  recently used one when no renderer is at that height yet.
   procedure Ensure_Renderer (Height : Positive) is
      use type Ada.Real_Time.Time;
      Fallbacks : Guikit.Text.Font_Path_Vectors.Vector;
      Status    : Guikit.Draw.Text_Render_Status;
      pragma Unreferenced (Status);
      Slot      : Positive := Pool'First;
   begin
      Uses := (if Uses = Natural'Last then 1 else Uses + 1);
      for Index in Pool'Range loop
         if Pool (Index).Height = Height and then Guikit.Text.Loaded (Pool (Index).R) then
            Pool (Index).Used := Uses;
            Current := Index;
            return;
         end if;
      end loop;
      if Failed_Height = Height and then Ada.Real_Time.Clock < Failed_At + Retry_Interval then
         return;
      end if;
      for Index in Pool'Range loop
         if Pool (Index).Used < Pool (Slot).Used then
            Slot := Index;
         end if;
      end loop;
      for Path of Files.Fonts.Fallback_Font_Paths loop
         Fallbacks.Append (Ada.Strings.Unbounded.To_String (Path));
      end loop;
      Status :=
        Guikit.Text.Initialize
          (R               => Pool (Slot).R,
           Font_Path       => Files.Fonts.Default_Font_Path,
           Fallback_Paths  => Fallbacks,
           Pixel_Size      => Height,
           Cell_Width      => Positive'Max (1, Height * 3 / 5),
           Cell_Height     => Height,
           --  Labels only: the window renderer's fonts decide how laid-out
           --  text (and its carets) is shaped, not this one's.
           Record_Coverage => False);
      Pool (Slot).Height := Height;
      Pool (Slot).Used := Uses;
      Current := Slot;
      Failed_Height := (if Guikit.Text.Loaded (Pool (Slot).R) then 0 else Height);
      Failed_At := Ada.Real_Time.Clock;
   end Ensure_Renderer;

   --  Where a label's glyphs left ink, so the bitmap can be cropped to it.
   type Ink_Bounds is record
      Min_C, Max_C, Min_R, Max_R : Natural := 0;
      Inked                      : Boolean := False;
   end record;

   function Clipped_Span (Offset : Float; Extent, Room : Natural) return Glyph_Span is
      Start : constant Integer :=
        Integer (Float'Rounding (Float'Max (Float (Integer'First / 2), Float'Min (Float (Integer'Last / 2), Offset))));
      Skip  : constant Natural := (if Start < 0 then Natural'Min (Extent, -Start) else 0);
      First : constant Natural := (if Start > 0 then Start else 0);
   begin
      if First >= Room or else Skip >= Extent then
         return (others => 0);
      end if;
      return (Source_Skip => Skip, Dest_First => First, Count => Natural'Min (Extent - Skip, Room - First));
   end Clipped_Span;

   --  Copies one glyph's coverage from the atlas into the W0 x H0 RGBA
   --  scratch buffer in the label colour, widening the inked bounds.
   procedure Composite_Glyph
     (G                   : Guikit.Draw.Glyph_Command;
      Atlas               : Atlas_Conversions.Object_Pointer;
      AW, AH, Atlas_Bytes : Natural;
      W0, H0              : Natural;
      Cr, Cg, Cb          : Interfaces.Unsigned_8;
      Buf                 : in out Guikit.Shared_Bytes.Byte_Vectors.Vector;
      Ink                 : in out Ink_Bounds)
   is
      --  The glyph's own pixels when it says where they are: the
      --  atlas may have grown taller while this text was packed.
      SX0 : constant Natural :=
        (if G.Atlas_W > 0 then G.Atlas_X else Natural (Float'Floor (G.U0 * Float (AW))));
      SY0 : constant Natural :=
        (if G.Atlas_W > 0 then G.Atlas_Y else Natural (Float'Floor (G.V0 * Float (AH))));
      GW  : constant Natural := Natural (Float'Rounding (Float'Max (0.0, G.Width)));
      GH  : constant Natural := Natural (Float'Rounding (Float'Max (0.0, G.Height)));
      Across : constant Glyph_Span := Clipped_Span (G.X, GW, W0);
      Down   : constant Glyph_Span := Clipped_Span (G.Y, GH, H0);
   begin
      if Across.Count = 0 or else Down.Count = 0
        or else SX0 + Across.Source_Skip >= AW or else SY0 + Down.Source_Skip >= AH
      then
         return;
      end if;
      declare
         SX_First : constant Natural := SX0 + Across.Source_Skip;
         SY_First : constant Natural := SY0 + Down.Source_Skip;
         Safe_W   : constant Natural := Natural'Min (Across.Count, AW - SX_First);
         Safe_H   : constant Natural := Natural'Min (Down.Count, AH - SY_First);
      begin
         for Y in 0 .. Safe_H - 1 loop
            for X in 0 .. Safe_W - 1 loop
               declare
                  SX    : constant Natural := SX_First + X;
                  SY    : constant Natural := SY_First + Y;
                  DX    : constant Natural := Across.Dest_First + X;
                  DY    : constant Natural := Down.Dest_First + Y;
                  A_Idx : constant Natural := SY * AW + SX + 1;
               begin
                  if A_Idx <= Atlas_Bytes then
                     declare
                        Alpha : constant Interfaces.Unsigned_8 := Atlas.all (A_Idx);
                        P     : constant Positive := Positive ((DY * W0 + DX) * 4 + 1);
                     begin
                        if Alpha > 0 then
                           Buf.Replace_Element (P, Cr);
                           Buf.Replace_Element (P + 1, Cg);
                           Buf.Replace_Element (P + 2, Cb);
                           Buf.Replace_Element (P + 3, Combined_Coverage (Buf.Element (P + 3), Alpha));
                           Ink.Min_C := Natural'Min (Ink.Min_C, DX);
                           Ink.Max_C := Natural'Max (Ink.Max_C, DX);
                           Ink.Min_R := Natural'Min (Ink.Min_R, DY);
                           Ink.Max_R := Natural'Max (Ink.Max_R, DY);
                           Ink.Inked := True;
                        end if;
                     end;
                  end if;
               end;
            end loop;
         end loop;
      end;
   end Composite_Glyph;

   --  The scratch buffer cropped to its inked bounds, so no transparent
   --  margin remains on any side.
   function Cropped
     (Buf : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      W0  : Natural;
      Ink : Ink_Bounds) return Label
   is
      CW : constant Natural := Ink.Max_C - Ink.Min_C + 1;
      CH : constant Natural := Ink.Max_R - Ink.Min_R + 1;
   begin
      return Out_Label : Label do
         Out_Label.Width  := CW;
         Out_Label.Height := CH;
         declare
            Pixels : Guikit.Shared_Bytes.Byte_Vectors.Vector :=
              Guikit.Shared_Bytes.Byte_Vectors.To_Vector (0, Ada.Containers.Count_Type (CW * CH * 4));
         begin
            for Row in 0 .. CH - 1 loop
               for Col in 0 .. CW - 1 loop
                  declare
                     Src : constant Positive :=
                       Positive (((Row + Ink.Min_R) * W0 + (Col + Ink.Min_C)) * 4 + 1);
                     Dst : constant Positive := Positive ((Row * CW + Col) * 4 + 1);
                  begin
                     Pixels.Replace_Element (Dst, Buf.Element (Src));
                     Pixels.Replace_Element (Dst + 1, Buf.Element (Src + 1));
                     Pixels.Replace_Element (Dst + 2, Buf.Element (Src + 2));
                     Pixels.Replace_Element (Dst + 3, Buf.Element (Src + 3));
                  end;
               end loop;
            end loop;
            Out_Label.Pixels := Guikit.Shared_Bytes.To_Shared (Pixels);
         end;
      end return;
   end Cropped;

   function Rasterize
     (Ext    : String;
      Height : Positive;
      Theme  : Guikit.Draw.Theme_Kind;
      Ink    : Guikit.Draw.Render_Color)
      return Label
   is
      use Guikit.Draw;
      Cmd    : Text_Command_Vectors.Vector;
      Empty  : Text_Command_Vectors.Vector;
      Result : Text_Render_Result;
      Color  : constant Palette_Color := Color_For (Ink, Theme);
      Cr     : constant Interfaces.Unsigned_8 := To_Byte (Color.R);
      Cg     : constant Interfaces.Unsigned_8 := To_Byte (Color.G);
      Cb     : constant Interfaces.Unsigned_8 := To_Byte (Color.B);
   begin
      Cmd.Append
        (Text_Command'
           (X             => 0,
            Y             => 0,
            Width         => Positive'Max (1, Ext'Length * Height * 2),
            Height        => Height,
            Text          => Ada.Strings.Unbounded.To_Unbounded_String (Ext),
            Color         => Canvas_Color,
            Truncated     => False,
            Scale_To_Box  => False,
            Align_End     => False,
            Italic        => False,
            Mirror_Glyph  => False,
            Cut_Columns   => Guikit.Draw.Auto_Cut,
            Clip_Bottom   => 0,
               Zoomed       => False));
      Result := Guikit.Text.Build_Glyphs (Pool (Current).R, Cmd, Empty);
      if Result.Status /= Text_Render_Success
        or else Result.Glyphs.Is_Empty
        or else Result.Atlas_Pixels = System.Null_Address
        or else Result.Atlas_Width = 0
        or else Result.Atlas_Height = 0
        or else Result.Atlas_Bytes = 0
        or else Result.Atlas_Bytes > Max_Atlas_Bytes
        or else Result.Atlas_Width > Result.Atlas_Bytes / Result.Atlas_Height
      then
         return (Width => 0, Height => 0, Pixels => Guikit.Shared_Bytes.Empty);
      end if;

      declare
         AW    : constant Natural := Result.Atlas_Width;
         AH    : constant Natural := Result.Atlas_Height;
         Atlas : constant Atlas_Conversions.Object_Pointer :=
           Atlas_Conversions.To_Pointer (Result.Atlas_Pixels);
         W0    : Natural := 0;
         H0    : Natural := 0;
      begin
         --  A glyph can start left of or above the origin (a negative bearing):
         --  coordinates are clamped at zero rather than raising.
         for G of Result.Glyphs loop
            W0 := Natural'Max (W0, Natural (Float'Ceiling (Float'Max (0.0, G.X + G.Width))));
            H0 := Natural'Max (H0, Natural (Float'Ceiling (Float'Max (0.0, G.Y + G.Height))));
         end loop;
         if W0 = 0 or else H0 = 0
           or else W0 > Max_Atlas_Bytes / 4
           or else H0 > Max_Atlas_Bytes / (W0 * 4)
         then
            return (Width => 0, Height => 0, Pixels => Guikit.Shared_Bytes.Empty);
         end if;

         declare
            Buf : Byte_Vectors.Vector :=
              Byte_Vectors.To_Vector (0, Ada.Containers.Count_Type (W0 * H0 * 4));
            Ink : Ink_Bounds := (Min_C => W0, Max_C => 0, Min_R => H0, Max_R => 0, Inked => False);
         begin
            --  Composite every glyph into a scratch buffer, tracking the inked bounds.
            for G of Result.Glyphs loop
               Composite_Glyph (G, Atlas, AW, AH, Result.Atlas_Bytes, W0, H0, Cr, Cg, Cb, Buf, Ink);
            end loop;
            if not Ink.Inked then
               return (Width => 0, Height => 0, Pixels => Guikit.Shared_Bytes.Empty);
            end if;
            return Cropped (Buf, W0, Ink);
         end;
      end;
   end Rasterize;

   function Label_For
     (Ext    : String;
      Height : Natural;
      Theme  : Guikit.Draw.Theme_Kind;
      Ink    : Guikit.Draw.Render_Color := Guikit.Draw.Text_Color)
      return Label
   is
      Key : constant String :=
        Theme_Tag (Theme) & ":" & Guikit.Draw.Render_Color'Image (Ink) & ":" & Natural'Image (Height) & ":" & Ext;
   begin
      if Ext = "" or else Height < 1 or else Height > Max_Label_Height then
         return (Width => 0, Height => 0, Pixels => Guikit.Shared_Bytes.Empty);
      end if;
      --  The renderer is (re)loaded only for a label not cached yet.
      if not Cache.Contains (Key) then
         Ensure_Renderer (Height);
         if Pool (Current).Height /= Height or else not Guikit.Text.Loaded (Pool (Current).R) then
            return (Width => 0, Height => 0, Pixels => Guikit.Shared_Bytes.Empty);
         end if;
         if Natural (Cache.Length) >= Max_Cached_Labels then
            Cache.Clear;
         end if;
         declare
            Made : Label;
         begin
            begin
               Made := Rasterize (Ext, Height, Theme, Ink);
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.Extension_Labels");
                  Note_Failure;
                  --  Kept as an empty label: one that cannot be drawn is not
                  --  tried again on every frame.
                  Made := (Width => 0, Height => 0, Pixels => Guikit.Shared_Bytes.Empty);
            end;
            Cache.Insert (Key, Made);
         end;
      end if;
      return Cache.Element (Key);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Extension_Labels");
         Note_Failure;
         return (Width => 0, Height => 0,
                 Pixels => Guikit.Shared_Bytes.Empty);
   end Label_For;

end Files.Extension_Labels;

with Ada.Containers;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Files.Diagnostics;
with Files.Timing;
with Files.Types;
with Interfaces;
with Pdflib;
with Pdflib.Diagnostics;
with Pdflib.Display_Lists;
with Pdflib.Documents;
with Pdflib.Geometry;
with Pdflib.Limits;
with Pdflib.Pages;
with Pdflib.Rendering;
with Pdflib.Text;

package body Files.Documents is

   use type Pdflib.Status;

   --  The standard fonts' directory (Set_Font_Directory): written at
   --  start-up, read by whatever task draws a page.
   protected Fonts is
      procedure Set (Path : String);
      function Get return String;
   private
      Directory : Files.Types.UString;
   end Fonts;

   protected body Fonts is
      procedure Set (Path : String) is
      begin
         Directory := Ada.Strings.Unbounded.To_Unbounded_String (Path);
      end Set;

      function Get return String is (Ada.Strings.Unbounded.To_String (Directory));
   end Fonts;

   procedure Set_Font_Directory (Path : String) is
   begin
      Fonts.Set (Path);
   end Set_Font_Directory;

   --  Pixels an inch at a page's own size.
   Own_Resolution : constant := 96.0;

   --  A place's parts as a page measures.
   Whole : constant Long_Float := Long_Float (Files.Document_Text.Whole);

   --  Open Path with the standard fonts, and count its pages: 0 when it
   --  cannot be read.
   procedure Open (Doc : in out Pdflib.Documents.Document; Path : String; Page_Count : out Natural) is
      Result    : Pdflib.Status;
      Directory : constant String := Fonts.Get;
   begin
      Page_Count := 0;
      Pdflib.Documents.Open_File (Doc, Path, Pdflib.Limits.Default_Profile, Result);
      if Result = Pdflib.Success then
         if Directory /= "" then
            --  A directory that is not there leaves such text out, as none does.
            Pdflib.Documents.Set_Standard_Font_Directory (Doc, Directory, Result);
         end if;
         Page_Count := Pdflib.Pages.Count (Doc);
      end if;
   end Open;

   --  Lay out one page; False when it cannot be. Without its pictures, which
   --  take most of the time, it does for reading its text.
   function Build
     (List     : in out Pdflib.Display_Lists.Display_List;
      Doc      : Pdflib.Documents.Document;
      Page     : Positive;
      Pictures : Boolean := True) return Boolean
   is
      Messages : Pdflib.Diagnostics.Diagnostic_List;
      Result   : Pdflib.Status;
   begin
      Pdflib.Display_Lists.Build
        (List, Doc, Page, Messages, Result, Pdflib.Display_Lists.Best_Effort, Pictures => Pictures);
      return Result in Pdflib.Success | Pdflib.Incomplete_Rendering;
   end Build;

   function Draw_Page
     (Path   : String;
      Page   : Positive;
      Width  : Natural;
      Height : Natural;
      Part   : Files.Document_Text.Page_Part := (others => <>)) return Page_Image
   is
      Doc      : Pdflib.Documents.Document;
      List     : Pdflib.Display_Lists.Display_List;
      Surface  : Pdflib.Rendering.Surface;
      Messages : Pdflib.Diagnostics.Diagnostic_List;
      Result   : Pdflib.Status := Pdflib.Success;
      Options  : Pdflib.Rendering.Render_Options := Pdflib.Rendering.Default_Options;
      Drawn    : Page_Image;
      Described : Pdflib.Pages.Page_Descriptor;

      --  Copy the surface's rows, each Stride bytes, as opaque RGBA.
      procedure Copy_Pixels is
         W      : constant Natural := Surface.Width;
         H      : constant Natural := Surface.Height;
         Stride : constant Natural := Surface.Stride;
         Raw    : constant Pdflib.Byte_Array := Surface.Bytes;
         To     : Natural := 0;
      begin
         if W = 0 or else H = 0 or else Stride < W * 4 then
            return;
         end if;
         Drawn.Image.Pixels.Set_Length (Ada.Containers.Count_Type (W * H * 4));
         for Y in 0 .. H - 1 loop
            for Offset in 0 .. W * 4 - 1 loop
               To := To + 1;
               Drawn.Image.Pixels.Replace_Element
                 (To, (if Offset mod 4 = 3 then 255 else Raw (Raw'First + Y * Stride + Offset)));
            end loop;
         end loop;
         Drawn.Image.Width := W;
         Drawn.Image.Height := H;
         Drawn.Image.Available := True;
      end Copy_Pixels;
   begin
      Open (Doc, Path, Drawn.Page_Count);
      if Page > Drawn.Page_Count or else not Build (List, Doc, Page) then
         return Drawn;
      end if;
      Options.Format := Pdflib.Rendering.RGBA8_Premultiplied;
      Options.Background := Pdflib.Rendering.Opaque_White;
      if Part.Width > 0 and then Part.Height > 0 then
         Pdflib.Pages.Get (Doc, Page, Described, Result);
         if Result /= Pdflib.Success then
            return Drawn;
         end if;
         Pdflib.Rendering.Render_Tile
           (List,
            Pdflib.Rendering.Page_Transform
              (List,
               72.0 * Pdflib.Rendering.Thumbnail_Resolution
                 (Described, Positive'Max (1, Part.Full_Width), Positive'Max (1, Part.Full_Height))),
            (X => Part.X, Y => Part.Y, Width => Natural'Min (Max_Side, Part.Width),
             Height => Natural'Min (Max_Side, Part.Height)),
            Surface, Messages, Result, Options);
         if Result in Pdflib.Success | Pdflib.Incomplete_Rendering and then not Surface.Is_Empty then
            Copy_Pixels;
         end if;
         return Drawn;
      end if;
      declare
         Region : Pdflib.Rendering.Pixel_Rectangle;
      begin
         if Width = 0 or else Height = 0 then
            Pdflib.Rendering.Page_Region (List, Own_Resolution, Region, Result);
            if Result /= Pdflib.Success then
               return Drawn;
            end if;
         else
            Region := (X => 0, Y => 0, Width => Width, Height => Height);
         end if;
         Pdflib.Rendering.Thumbnail
           (List, Positive'Max (1, Natural'Min (Max_Side, Region.Width)),
            Positive'Max (1, Natural'Min (Max_Side, Region.Height)), Surface, Messages, Result, Options);
      end;
      if Result in Pdflib.Success | Pdflib.Incomplete_Rendering and then not Surface.Is_Empty then
         Copy_Pixels;
      end if;
      return Drawn;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Documents");
         return (Page_Count => Drawn.Page_Count, others => <>);
   end Draw_Page;

   --  Extracted characters as one line.
   function One_Line (Characters : Wide_Wide_String) return String is
      Line : Wide_Wide_String := Characters;
   begin
      for Char of Line loop
         if Wide_Wide_Character'Pos (Char) < 32 then
            Char := ' ';
         end if;
      end loop;
      return Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Line);
   end One_Line;

   --  The text of a page laid out.
   function Text_Of (List : Pdflib.Display_Lists.Display_List) return Files.Document_Text.Page_Text is
      Extracted : Pdflib.Text.Extracted_Text;
      Messages  : Pdflib.Diagnostics.Diagnostic_List;
      Result    : Pdflib.Status;
      Region    : Pdflib.Rendering.Pixel_Rectangle;
      --  Points across and down from the page's top left corner.
      To_Page   : constant Pdflib.Geometry.Matrix := Pdflib.Rendering.Page_Transform (List, 72.0);

      function Part (Value : Long_Float; Size : Natural) return Interfaces.Unsigned_16 is
        (Interfaces.Unsigned_16
           (Long_Float'Max (0.0, Long_Float'Min (1.0, Value / Long_Float (Natural'Max (1, Size)))) * Whole));

      function Box_Of (Index : Positive) return Files.Document_Text.Page_Box is
         Cluster : constant Natural := Pdflib.Text.Cluster_Of (Extracted, Index);
         Low_X, Low_Y   : Long_Float := Long_Float'Last;
         High_X, High_Y : Long_Float := 0.0;
      begin
         if Cluster = 0 then
            return (others => 0);
         end if;
         for Corner of Pdflib.Text.Cluster (Extracted, Cluster).Box loop
            declare
               Point : constant Pdflib.Geometry.Point := Pdflib.Geometry.Apply (To_Page, Corner);
            begin
               Low_X := Long_Float'Min (Low_X, Point.X);
               Low_Y := Long_Float'Min (Low_Y, Point.Y);
               High_X := Long_Float'Max (High_X, Point.X);
               High_Y := Long_Float'Max (High_Y, Point.Y);
            end;
         end loop;
         return
           (Left   => Part (Low_X, Region.Width),
            Top    => Part (Low_Y, Region.Height),
            Right  => Part (High_X, Region.Width),
            Bottom => Part (High_Y, Region.Height));
      end Box_Of;
   begin
      return Page : Files.Document_Text.Page_Text do
         Pdflib.Rendering.Page_Region (List, 72.0, Region, Result);
         Pdflib.Text.Extract (List, Extracted, Messages, Result);
         if Result in Pdflib.Success | Pdflib.Incomplete_Text then
            declare
               Characters : constant Wide_Wide_String := Pdflib.Text.Text (Extracted);
            begin
               for Index in 1 .. Characters'Length loop
                  Page.Boxes.Append (Box_Of (Index));
               end loop;
               Page.Text := Ada.Strings.Unbounded.To_Unbounded_String (One_Line (Characters));
            end;
         end if;
      end return;
   end Text_Of;

   function Read_Text (Path : String; First_Page : Positive; For_Time : Duration := 0.25) return Text_Read is
      Started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Doc     : Pdflib.Documents.Document;
      Found   : Text_Read;
   begin
      Open (Doc, Path, Found.Page_Count);
      for Page in First_Page .. Found.Page_Count loop
         declare
            List : Pdflib.Display_Lists.Display_List;
            Text : Files.Document_Text.Page_Text;
         begin
            if Build (List, Doc, Page, Pictures => False) then
               Text := Text_Of (List);
            end if;
            Found.Pages.Append (Text);
         exception
            when Swallowed : others =>
               Files.Diagnostics.Note (Swallowed, "Files.Documents");
               Found.Pages.Append (Files.Document_Text.Page_Text'(others => <>));
         end;
         exit when Files.Timing.Elapsed (Ada.Real_Time.Clock, Started, Ada.Real_Time.To_Time_Span (For_Time));
      end loop;
      return Found;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Documents");
         return Found;
   end Read_Text;

   procedure Read_Pages
     (Path   : String;
      Visit  : not null access function (Page : Positive; Text : String) return Boolean;
      Opened : out Boolean)
   is
      Doc        : Pdflib.Documents.Document;
      Page_Count : Natural;

      --  A page's text, empty when it cannot be read.
      function Text_On (Page : Positive) return String is
         List      : Pdflib.Display_Lists.Display_List;
         Extracted : Pdflib.Text.Extracted_Text;
         Messages  : Pdflib.Diagnostics.Diagnostic_List;
         Result    : Pdflib.Status;
      begin
         if Build (List, Doc, Page, Pictures => False) then
            Pdflib.Text.Extract (List, Extracted, Messages, Result);
            if Result in Pdflib.Success | Pdflib.Incomplete_Text then
               return One_Line (Pdflib.Text.Text (Extracted));
            end if;
         end if;
         return "";
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.Documents");
            return "";
      end Text_On;
   begin
      Opened := False;
      Open (Doc, Path, Page_Count);
      Opened := Page_Count > 0;
      for Page in 1 .. Page_Count loop
         exit when not Visit (Page, Text_On (Page));
      end loop;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Documents");
         Opened := False;
   end Read_Pages;

end Files.Documents;

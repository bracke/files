with Ada.Containers;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Unchecked_Deallocation;
with Files.Diagnostics;
with Files.Documents.Held_Files;
with Files.Timing;
with Interfaces;
with System.Multiprocessors;
with Pdflib;
with Pdflib.Contexts;
with Pdflib.Diagnostics;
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

   --  The usual limits, with room for a page's strips drawn at once.
   Limits : constant Pdflib.Limits.Limit_Profile :=
     (Pdflib.Limits.Default_Profile with delta Max_Concurrent_Operations => 16);

   --  A document being read, and what it is read from, which outlives it.
   type Held_Document is limited record
      Input   : aliased Held_Files.Held_File;
      Context : Pdflib.Contexts.Context;
      Doc     : Pdflib.Documents.Document;
   end record;

   procedure Free is new Ada.Unchecked_Deallocation (Held_Document, Held_Access);

   --  Open Path with the standard fonts, and count its pages: 0 when it
   --  cannot be read.
   procedure Open (Held : in out Held_Document; Path : String; Page_Count : out Natural) is
      Doc       : Pdflib.Documents.Document renames Held.Doc;
      Opened    : Boolean;
      Result    : Pdflib.Status;
      Directory : constant String := Fonts.Get;
   begin
      Page_Count := 0;
      Held_Files.Open (Held.Input, Path, Opened);
      if not Opened then
         return;
      end if;
      Held.Context.Create (Limits, Result);
      if Result = Pdflib.Success then
         Pdflib.Documents.Open_Source (Doc, Held.Input'Unchecked_Access, Held.Context, Result);
      end if;
      if Result = Pdflib.Success then
         if Directory /= "" then
            --  A directory that is not there leaves such text out, as none does.
            Pdflib.Documents.Set_Standard_Font_Directory (Doc, Directory, Result);
         end if;
         Page_Count := Pdflib.Pages.Count (Doc);
      end if;
   end Open;

   --  Lay out one page for its text, without its pictures, which take most of
   --  the time; False when it cannot be.
   function Build
     (List     : in out Pdflib.Display_Lists.Display_List;
      Doc      : Pdflib.Documents.Document;
      Page     : Positive) return Boolean
   is
      Messages : Pdflib.Diagnostics.Diagnostic_List;
      Result   : Pdflib.Status;
   begin
      Pdflib.Display_Lists.Build
        (List, Doc, Page, Messages, Result, Pdflib.Display_Lists.Best_Effort, Pictures => False);
      return Result in Pdflib.Success | Pdflib.Incomplete_Rendering;
   end Build;

   function Is_Open (Document : Open_Document) return Boolean is (Document.Page_Count > 0);

   procedure Stop (Document : in out Open_Document) is
   begin
      Pdflib.Cancellation.Request (Document.Stopped);
   end Stop;

   procedure Resume (Document : in out Open_Document) is
   begin
      Pdflib.Cancellation.Reset (Document.Stopped);
   end Resume;

   --  Close the file and forget its pages.
   procedure Close (Document : in out Open_Document) is
   begin
      for Kept of Document.Pages loop
         Pdflib.Display_Lists.Clear (Kept.List);
         Kept.Page := 0;
      end loop;
      Document.Page_Count := 0;
      if Document.Held /= null then
         Pdflib.Documents.Close (Document.Held.Doc);
         Free (Document.Held);
      end if;
   end Close;

   overriding procedure Finalize (Document : in out Open_Document) is
   begin
      Close (Document);
   end Finalize;

   --  Page's place among Document's pages laid out, laid out now unless it is
   --  there with pictures fine enough for Resolution pixels a point (0 for
   --  as fine as they are); 0 when it cannot be.
   function Laid_Out
     (Document : in out Open_Document; Page : Positive; Resolution : Long_Float) return Natural
   is
      --  A little coarser than drawn does not show.
      Slack    : constant := 1.02;
      Messages : Pdflib.Diagnostics.Diagnostic_List;
      Result   : Pdflib.Status;
   begin
      for Index in Document.Pages'Range loop
         if Document.Pages (Index).Page = Page then
            Document.Last := Index;
            if Document.Pages (Index).Resolution = 0.0
              or else (Resolution > 0.0 and then Resolution <= Document.Pages (Index).Resolution * Slack)
            then
               return Index;
            end if;
            exit;
         elsif Index = Document.Pages'Last then
            --  The one not used last makes room.
            Document.Last := 3 - Document.Last;
         end if;
      end loop;
      declare
         Kept : Laid_Out_Page renames Document.Pages (Document.Last);
      begin
         Kept.Page := 0;
         Pdflib.Display_Lists.Build
           (Kept.List, Document.Held.Doc, Page, Messages, Result, Pdflib.Display_Lists.Best_Effort,
            Cancel => Document.Stopped'Unchecked_Access, Image_Resolution => Resolution);
         if Result in Pdflib.Success | Pdflib.Incomplete_Rendering then
            Kept.Page := Page;
            --  Without a picture decoded smaller than it is, the page is as
            --  sharp at any size.
            Kept.Resolution :=
              (if (for some Image in 1 .. Pdflib.Display_Lists.Image_Count (Kept.List) =>
                     Pdflib.Display_Lists.Image (Kept.List, Image).Reduced)
               then Resolution else 0.0);
            return Document.Last;
         end if;
         return 0;
      end;
   end Laid_Out;

   --  The surface's rows, each Stride bytes, as opaque RGBA after what Image
   --  holds.
   procedure Append_Rows (Image : in out Files.Images.Decoded_Image; Surface : Pdflib.Rendering.Surface) is
      Raw    : constant Pdflib.Byte_Array := Surface.Bytes;
      Stride : constant Natural := Surface.Stride;
      Start  : constant Natural := Natural (Image.Pixels.Length);
      To     : Natural := Start;
   begin
      Image.Pixels.Set_Length (Ada.Containers.Count_Type (Start + Surface.Width * Surface.Height * 4));
      for Y in 0 .. Surface.Height - 1 loop
         for Offset in 0 .. Surface.Width * 4 - 1 loop
            To := To + 1;
            Image.Pixels.Replace_Element
              (To, (if Offset mod 4 = 3 then 255 else Raw (Raw'First + Y * Stride + Offset)));
         end loop;
      end loop;
   end Append_Rows;

   --  Draw Area of a page laid out, in strips side by side, a task each: the
   --  same pixels as in one go.
   procedure Draw_Area
     (Document   : in out Open_Document;
      Index      : Positive;
      Resolution : Long_Float;
      Area       : Pdflib.Rendering.Pixel_Rectangle;
      Image      : in out Files.Images.Decoded_Image)
   is
      List      : Pdflib.Display_Lists.Display_List renames Document.Pages (Index).List;
      --  More of them than this gain nothing.
      Most      : constant := 8;
      --  A strip's lowest height worth a task.
      Low       : constant := 128;
      Count     : constant Positive :=
        Positive'Max
          (1, Natural'Min
                (Natural'Min (Most, Positive (System.Multiprocessors.Number_Of_CPUs)), Area.Height / Low));
      Transform : constant Pdflib.Geometry.Matrix := Pdflib.Rendering.Page_Transform (List, 72.0 * Resolution);
      Options   : constant Pdflib.Rendering.Render_Options :=
        (Pdflib.Rendering.Default_Options with delta
           Format => Pdflib.Rendering.RGBA8_Premultiplied, Background => Pdflib.Rendering.Opaque_White);
      Surfaces  : array (1 .. Count) of Pdflib.Rendering.Surface;

      function Top (Strip : Natural) return Natural is (Area.Height * Strip / Count);

      procedure Draw_Strip (Strip : Positive) is
         Messages : Pdflib.Diagnostics.Diagnostic_List;
         Result   : Pdflib.Status;
      begin
         Pdflib.Rendering.Render_Tile
           (List, Transform,
            (X => Area.X, Y => Area.Y + Top (Strip - 1), Width => Area.Width,
             Height => Top (Strip) - Top (Strip - 1)),
            Surfaces (Strip), Messages, Result, Options, Cancel => Document.Stopped'Unchecked_Access);
         if Result not in Pdflib.Success | Pdflib.Incomplete_Rendering then
            Surfaces (Strip).Clear;
         end if;
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.Documents");
            Surfaces (Strip).Clear;
      end Draw_Strip;
   begin
      if Count = 1 then
         Draw_Strip (1);
      else
         declare
            --  A page's drawing nests: the stack every decode here gets.
            task type Drawer (Strip : Positive) with Storage_Size => 32 * 1024 * 1024;

            task body Drawer is
            begin
               Draw_Strip (Strip);
            end Drawer;

            type Drawer_Access is access Drawer;
            Drawers : array (1 .. Count) of Drawer_Access;
         begin
            for Strip in Drawers'Range loop
               Drawers (Strip) := new Drawer (Strip);
            end loop;
         end;
      end if;
      if (for some Surface of Surfaces => Surface.Is_Empty) then
         return;
      end if;
      for Surface of Surfaces loop
         Append_Rows (Image, Surface);
      end loop;
      Image.Width := Area.Width;
      Image.Height := Area.Height;
      Image.Available := True;
   end Draw_Area;

   --  Draw_Page, leaving the file open.
   procedure Draw_Held
     (Document : in out Open_Document;
      Path     : String;
      Stamp    : String;
      Page     : Positive;
      Width    : Natural;
      Height   : Natural;
      Part     : Files.Document_Text.Page_Part;
      Drawn    : out Page_Image)
   is
      use Ada.Strings.Unbounded;
      Described  : Pdflib.Pages.Page_Descriptor;
      Result     : Pdflib.Status;
      Is_Part    : constant Boolean := Part.Width > 0 and then Part.Height > 0;
      Resolution : Long_Float;
      Index      : Natural;
      Area       : Pdflib.Rendering.Pixel_Rectangle;
      Is_Same    : Boolean := False;
   begin
      Drawn := (others => <>);
      if Is_Open (Document) then
         --  Closed since the last page was drawn; replaced meanwhile, it is
         --  read anew.
         Held_Files.Take_Up (Document.Held.Input, Is_Same);
      end if;
      if not Is_Same or else To_String (Document.Path) /= Path or else To_String (Document.Stamp) /= Stamp then
         Close (Document);
         Document.Path := To_Unbounded_String (Path);
         Document.Stamp := To_Unbounded_String (Stamp);
         Document.Held := new Held_Document;
         Open (Document.Held.all, Path, Document.Page_Count);
      end if;
      Drawn.Page_Count := Document.Page_Count;
      if Page > Drawn.Page_Count then
         return;
      end if;
      Pdflib.Pages.Get (Document.Held.Doc, Page, Described, Result);
      if Result /= Pdflib.Success then
         return;
      end if;
      --  Pixels a point: a box holds the page, a part is of one so large.
      Resolution :=
        (if Is_Part
         then Pdflib.Rendering.Thumbnail_Resolution
                (Described, Positive'Max (1, Part.Full_Width), Positive'Max (1, Part.Full_Height))
         elsif Width = 0 or else Height = 0
         then Long_Float'Min
                (Own_Resolution / 72.0, Pdflib.Rendering.Thumbnail_Resolution (Described, Max_Side, Max_Side))
         else Pdflib.Rendering.Thumbnail_Resolution
                (Described, Natural'Min (Max_Side, Width), Natural'Min (Max_Side, Height)));
      if not (Resolution > 0.0) then
         return;
      end if;
      Index := Laid_Out (Document, Page, Resolution);
      if Index = 0 then
         return;
      end if;
      if Is_Part then
         Area := (X => Part.X, Y => Part.Y, Width => Natural'Min (Max_Side, Part.Width),
                  Height => Natural'Min (Max_Side, Part.Height));
      else
         Pdflib.Rendering.Page_Region (Document.Pages (Index).List, 72.0 * Resolution, Area, Result);
         if Result /= Pdflib.Success then
            return;
         end if;
         Area :=
           (X => 0, Y => 0,
            Width  => Positive'Max
              (1, Natural'Min (Area.Width, (if Width = 0 then Max_Side else Natural'Min (Max_Side, Width)))),
            Height => Positive'Max
              (1, Natural'Min (Area.Height, (if Height = 0 then Max_Side else Natural'Min (Max_Side, Height)))));
      end if;
      Draw_Area (Document, Index, Resolution, Area, Drawn.Image);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Documents");
         Drawn := (Page_Count => Document.Page_Count, others => <>);
   end Draw_Held;

   procedure Draw_Page
     (Document : in out Open_Document;
      Path     : String;
      Stamp    : String;
      Page     : Positive;
      Width    : Natural;
      Height   : Natural;
      Part     : Files.Document_Text.Page_Part;
      Drawn    : out Page_Image) is
   begin
      Draw_Held (Document, Path, Stamp, Page, Width, Height, Part, Drawn);
      if Document.Held /= null then
         Held_Files.Let_Go (Document.Held.Input);
      end if;
   end Draw_Page;

   function Draw_Page
     (Path   : String;
      Page   : Positive;
      Width  : Natural;
      Height : Natural;
      Part   : Files.Document_Text.Page_Part := (others => <>)) return Page_Image
   is
      Document : Open_Document;
   begin
      return Drawn : Page_Image do
         Draw_Page (Document, Path, "", Page, Width, Height, Part, Drawn);
      end return;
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
      Held    : Held_Document;
      Found   : Text_Read;
   begin
      Open (Held, Path, Found.Page_Count);
      for Page in First_Page .. Found.Page_Count loop
         declare
            List : Pdflib.Display_Lists.Display_List;
            Text : Files.Document_Text.Page_Text;
         begin
            if Build (List, Held.Doc, Page) then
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
      Held       : Held_Document;
      Page_Count : Natural;

      --  A page's text, empty when it cannot be read.
      function Text_On (Page : Positive) return String is
         List      : Pdflib.Display_Lists.Display_List;
         Extracted : Pdflib.Text.Extracted_Text;
         Messages  : Pdflib.Diagnostics.Diagnostic_List;
         Result    : Pdflib.Status;
      begin
         if Build (List, Held.Doc, Page) then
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
      Open (Held, Path, Page_Count);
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

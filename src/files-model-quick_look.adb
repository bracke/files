with Interfaces;

with Files.File_System_Types;
with Files.Model.Support;
with Files.Regexp_Search;
with Files.Timing;

package body Files.Model.Quick_Look is

   use Ada.Strings.Unbounded;
   use type Files.File_System_Types.Held_Text;
   use Files.Model.Support;
   use type Files.UI_Types.Focus_Target;

   --  The zoom's steps, in percent.
   Zoom_Levels : constant array (Positive range <>) of Positive :=
     [Files.Quick_Look.Least_Zoom, 33, 50, 67, 80, 100, 125, 150, 200, 300, 400, 600, Files.Quick_Look.Most_Zoom];

   --  The longest side a whole page is drawn at for a zoom; past it only the
   --  part shown is drawn sharp (Wanted_Part).
   Max_Page_Side : constant := 2_048;

   --  Whether the preview is cut to the box, with scroll bars: at full size,
   --  and an image or a document's page zoomed past the box.
   function At_Own_Size (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Full_Size
      or else (Model.Quick_Look.Zoom > 100
               and then Files.Quick_Look."=" (Model.Quick_Look.Content.Kind, Files.Quick_Look.Image_Content)));

   --  The W x H part of an RGBA image Source_Width wide whose top left
   --  corner is at X0, Y0, read without copying the whole image.
   function Cut
     (Source       : Guikit.Shared_Bytes.Bytes;
      Source_Width : Positive;
      X0, Y0, W, H : Natural)
      return Guikit.Shared_Bytes.Byte_Vectors.Vector
   is
      Part : Guikit.Shared_Bytes.Byte_Vectors.Vector;
   begin
      Part.Set_Length (Ada.Containers.Count_Type (W * H * 4));
      for Row in 0 .. H - 1 loop
         declare
            From : constant Natural := ((Y0 + Row) * Source_Width + X0) * 4;
            To   : constant Natural := Row * W * 4;
         begin
            for K in 1 .. W * 4 loop
               Part.Replace_Element (To + K, Guikit.Shared_Bytes.Element (Source, From + K));
            end loop;
         end;
      end loop;
      return Part;
   end Cut;

   --  As Cut, of the image stretched to Width x Height.
   function Cut_Stretched
     (Source        : Guikit.Shared_Bytes.Bytes;
      Source_Width  : Positive;
      Source_Height : Positive;
      Width, Height : Positive;
      X0, Y0, W, H  : Natural)
      return Guikit.Shared_Bytes.Byte_Vectors.Vector
   is
      --  Between which two of the image's pixels one shown lies, and how far
      --  toward the second, of 256.
      type Place is record
         Low, High, Toward : Natural := 0;
      end record;

      function Place_Of (Shown, Shown_Size, Size : Natural) return Place is
         At_256 : constant Long_Long_Integer :=
           Long_Long_Integer'Max
             (0,
              Long_Long_Integer (2 * Shown + 1) * Long_Long_Integer (Size) * 128 / Long_Long_Integer (Shown_Size)
              - 128);
         Low    : constant Natural := Natural'Min (Size - 1, Natural (At_256 / 256));
      begin
         return (Low => Low, High => Natural'Min (Size - 1, Low + 1), Toward => Natural (At_256 mod 256));
      end Place_Of;

      Columns : constant array (Natural range 0 .. W - 1) of Place :=
        [for X in 0 .. W - 1 => Place_Of (X0 + X, Width, Source_Width)];
      Part    : Guikit.Shared_Bytes.Byte_Vectors.Vector;
   begin
      Part.Set_Length (Ada.Containers.Count_Type (W * H * 4));
      for Y in 0 .. H - 1 loop
         declare
            Row  : constant Place := Place_Of (Y0 + Y, Height, Source_Height);
            Low  : constant Natural := Row.Low * Source_Width * 4;
            High : constant Natural := Row.High * Source_Width * 4;
         begin
            for X in Columns'Range loop
               for Channel in 1 .. 4 loop
                  declare
                     Column : Place renames Columns (X);

                     function Mixed (Line : Natural) return Natural is
                       (Natural (Guikit.Shared_Bytes.Element (Source, Line + Column.Low * 4 + Channel))
                        * (256 - Column.Toward)
                        + Natural (Guikit.Shared_Bytes.Element (Source, Line + Column.High * 4 + Channel))
                          * Column.Toward);
                  begin
                     Part.Replace_Element
                       ((Y * W + X) * 4 + Channel,
                        Interfaces.Unsigned_8
                          ((Mixed (Low) * (256 - Row.Toward) + Mixed (High) * Row.Toward) / 65_536));
                  end;
               end loop;
            end loop;
         end;
      end loop;
      return Part;
   end Cut_Stretched;

   --  Show the page Width x Height, its middle -- or the place a zoom holds
   --  (Hold) -- where it was in the box.
   procedure Show_At (Look : in out Quick_Look_State; Width, Height : Natural) is

      --  How far it is scrolled along one side, what was at Place in the box
      --  staying there.
      function Carried (Scroll, Box, Old_Size, New_Size : Natural; Place : Integer) return Natural is
         --  What is smaller than the box is shown in its middle.
         At_Old : constant Integer := Scroll + Place - Natural'Max (0, Box - Old_Size) / 2;
         Kept   : constant Natural := Integer'Max (0, Integer'Min (Old_Size, At_Old));
      begin
         return Natural
           (Long_Long_Integer'Max
              (0,
               Long_Long_Integer (Kept) * Long_Long_Integer (New_Size) / Long_Long_Integer (Natural'Max (1, Old_Size))
               - Long_Long_Integer (Place)));
      end Carried;
   begin
      if Width /= Look.Full_Width or else Height /= Look.Full_Height then
         Look.Scroll_X := Carried
           (Look.Scroll_X, Look.Box_Width, Look.Full_Width, Width,
            (if Look.Hold then Look.Hold_X else Look.Box_Width / 2));
         Look.Scroll_Y := Carried
           (Look.Scroll_Y, Look.Box_Height, Look.Full_Height, Height,
            (if Look.Hold then Look.Hold_Y else Look.Box_Height / 2));
         Look.Full_Width := Width;
         Look.Full_Height := Height;
      end if;
   end Show_At;

   --  How large a page whose pixels are Width x Height is shown: at full
   --  size that large, else fitted to the box and zoomed, whatever size it
   --  is drawn at yet.
   procedure Page_Size (Look : Quick_Look_State; Width, Height : in out Natural) is
      Across : constant Long_Long_Integer := Long_Long_Integer (Look.Box_Width) * Long_Long_Integer (Look.Zoom) / 100;
      Down   : constant Long_Long_Integer := Long_Long_Integer (Look.Box_Height) * Long_Long_Integer (Look.Zoom) / 100;
      W      : constant Long_Long_Integer := Long_Long_Integer (Width);
      H      : constant Long_Long_Integer := Long_Long_Integer (Height);
      To_W   : Long_Long_Integer := Across;
      To_H   : Long_Long_Integer := Down;
   begin
      if Look.Full_Size or else W = 0 or else H = 0 or else Across = 0 or else Down = 0 then
         return;
      elsif Across * H <= Down * W then
         To_H := Long_Long_Integer'Max (1, (Across * H + W / 2) / W);
      else
         To_W := Long_Long_Integer'Max (1, (Down * W + H / 2) / H);
      end if;
      --  Drawn for this size, it is a pixel off at most: not stretched.
      if abs (To_W - W) > 1 or else abs (To_H - H) > 1 then
         Width := Natural (To_W);
         Height := Natural (To_H);
      end if;
   end Page_Size;

   --  Whether the content's pixels are a whole image, of the page shown.
   function Has_Fitted (Content : Files.Quick_Look.Quick_Look_Content) return Boolean is
     (Files.Quick_Look."=" (Content.Kind, Files.Quick_Look.Image_Content)
      and then Content.Image_Width > 0 and then Content.Image_Height > 0
      and then Content.Image_Page = (if Content.Document then Content.Page else 0)
      and then Guikit.Shared_Bytes.Length (Content.Image_Pixels) = Content.Image_Width * Content.Image_Height * 4);

   --  Have a zoom past the box begin from the whole of the image or page, as
   --  it is fitted, not from where it was once zoomed or scrolled.
   procedure Start_Fitted (Look : in out Quick_Look_State) is
      Zoom : constant Positive := Look.Zoom;
   begin
      Look.Full_Width := Look.Source_Width;
      Look.Full_Height := Look.Source_Height;
      Look.Zoom := 100;
      Page_Size (Look, Look.Full_Width, Look.Full_Height);
      Look.Zoom := Zoom;
      Look.Scroll_X := 0;
      Look.Scroll_Y := 0;
   end Start_Fitted;

   --  Zoomed past the box, show the image or the document's page at its new
   --  size at once, stretched: from the fitted one, until it is drawn that
   --  large or, an image, is here at its own size.
   procedure Follow_Zoom (Look : in out Quick_Look_State) is
      Fresh         : constant Boolean := Look.Full_Width = 0;
      Width, Height : Natural;
   begin
      if not Look.Open or else Look.Full_Size or else Look.Zoom <= 100 or else Look.Box_Width = 0
        or else Look.Box_Height = 0
      then
         return;
      elsif Fresh or else (not Look.Content.Document and then not Look.Full_Own) then
         if not Has_Fitted (Look.Content) then
            return;
         end if;
         Look.Full := Look.Content.Image_Pixels;
         Look.Source_Width := Look.Content.Image_Width;
         Look.Source_Height := Look.Content.Image_Height;
         Look.Full_Page := Look.Content.Image_Page;
         Look.Full_Box_Width := 0;
         Look.Full_Box_Height := 0;
      end if;
      Width := Look.Source_Width;
      Height := Look.Source_Height;
      if Fresh and then Look.Hold then
         Start_Fitted (Look);
      end if;
      Page_Size (Look, Width, Height);
      if Fresh and then not Look.Hold then
         Look.Full_Width := Width;
         Look.Full_Height := Height;
         --  An image from its middle, a page from its top.
         Look.Scroll_X := Natural'Max (0, Width - Look.Box_Width) / 2;
         Look.Scroll_Y :=
           (if not Look.Content.Document then Natural'Max (0, Height - Look.Box_Height) / 2
            elsif Look.From_End then Height
            else 0);
      else
         Show_At (Look, Width, Height);
      end if;
   end Follow_Zoom;

   --  Whether the match shown is on the document's page shown.
   function Match_Is_Here (Look : Quick_Look_State) return Boolean is
     (Look.Search.Current > 0 and then Look.Content.Document
      and then Look.Search.Matches (Look.Search.Current).Line = Look.Content.Page);

   --  The text of the document's page shown, as far as it is read.
   function Shown_Page (Look : Quick_Look_State) return Files.Document_Text.Page_Text is
     (if Look.Content.Page <= Natural (Look.Text.Length) then Look.Text (Look.Content.Page)
      elsif Look.Page_Text_Of = Look.Content.Page then Look.Page_Text
      else (others => <>));

   --  Whether something is selected.
   function Selects (Look : Quick_Look_State) return Boolean is
     (Look.Open and then Guikit.Text_Preview."<" (Look.Selection.Shown.From, Look.Selection.Shown.To));

   --  Where a match in a document is on its page.
   function Boxes_Of
     (Look  : Quick_Look_State;
      Found : Guikit.Text_Preview.Match) return Files.Document_Text.Box_Vectors.Vector is
     (Files.Document_Text.Boxes_Of (Look.Text (Found.Line), Found.First, Found.Last));

   --  Mark a document's matches, and what is selected, on its page: Part is Width x Height pixels
   --  at X0, Y0 of the page drawn Page_Width x Page_Height.
   procedure Mark_Matches
     (Look                    : Quick_Look_State;
      Part                    : in out Guikit.Shared_Bytes.Byte_Vectors.Vector;
      X0, Y0, Width, Height   : Natural;
      Page_Width, Page_Height : Natural)
   is
      procedure Mark (Boxes : Files.Document_Text.Box_Vectors.Vector; Kind : Files.Quick_Look.Mark_Kind) is
      begin
         for Box of Boxes loop
            Files.Quick_Look.Mark
              (Part, Width, Height,
               Left   => Files.Document_Text.Pixel_Of (Box.Left, Page_Width) - X0,
               Top    => Files.Document_Text.Pixel_Of (Box.Top, Page_Height) - Y0,
               Right  => Files.Document_Text.Pixel_Of (Box.Right, Page_Width) - X0,
               Bottom => Files.Document_Text.Pixel_Of (Box.Bottom, Page_Height) - Y0,
               Kind   => Kind);
         end loop;
      end Mark;
   begin
      if Selects (Look) then
         Mark (Files.Document_Text.Boxes_Of
                 (Shown_Page (Look), Look.Selection.Shown.From.Byte, Look.Selection.Shown.To.Byte - 1),
               Files.Quick_Look.Selection_Mark);
      end if;
      for Index in 1 .. Natural (Look.Search.Matches.Length) loop
         if Look.Search.Matches (Index).Line = Look.Content.Page then
            Mark (Boxes_Of (Look, Look.Search.Matches (Index)),
                  (if Index = Look.Search.Current then Files.Quick_Look.Current_Match_Mark
                   else Files.Quick_Look.Match_Mark));
         end if;
      end loop;
   end Mark_Matches;

   --  Whether matches or a selection are to be marked on the page Shown is of.
   function Has_Marks (Look : Quick_Look_State; Shown : Natural) return Boolean is
     (Look.Content.Document and then Shown = Look.Content.Page
      and then (Selects (Look) or else (for some Found of Look.Search.Matches => Found.Line = Look.Content.Page)));

   --  Scroll the page at its own size to the match shown, a third of the
   --  W x H box above and before it, when that is outside the box.
   procedure Scroll_To_Match (Look : in out Quick_Look_State; W, H : Positive) is
      Boxes : constant Files.Document_Text.Box_Vectors.Vector :=
        Boxes_Of (Look, Look.Search.Matches (Look.Search.Current));

      procedure Bring (Scroll : in out Natural; Low, High, Shown : Natural) is
      begin
         if Low < Scroll or else High > Scroll + Shown then
            Scroll := Natural'Max (0, Low - Shown / 3);
         end if;
      end Bring;
   begin
      Look.Search.Reveal := False;
      if not Boxes.Is_Empty then
         Bring (Look.Scroll_X,
                Files.Document_Text.Pixel_Of (Boxes.First_Element.Left, Look.Full_Width),
                Files.Document_Text.Pixel_Of (Boxes.First_Element.Right, Look.Full_Width), W);
         Bring (Look.Scroll_Y,
                Files.Document_Text.Pixel_Of (Boxes.First_Element.Top, Look.Full_Height),
                Files.Document_Text.Pixel_Of (Boxes.First_Element.Bottom, Look.Full_Height), H);
      end if;
   end Scroll_To_Match;

   --  Whether the part of the page drawn sharp holds all that the box shows.
   function Part_Covers (Look : Quick_Look_State) return Boolean is
     (Look.Part_Of.Width > 0 and then Look.Part_Page = Look.Content.Page and then Look.Part_Page = Look.Full_Page
      and then Look.Part_Of.Full_Width = Look.Full_Width and then Look.Part_Of.Full_Height = Look.Full_Height
      and then Look.Scroll_X >= Look.Part_Of.X and then Look.Scroll_Y >= Look.Part_Of.Y
      and then Look.Scroll_X + Natural'Min (Look.Full_Width, Look.Box_Width) <= Look.Part_Of.X + Look.Part_Of.Width
      and then Look.Scroll_Y + Natural'Min (Look.Full_Height, Look.Box_Height)
               <= Look.Part_Of.Y + Look.Part_Of.Height);

   --  At full size, the part of the image at its own size that the box
   --  holds, from the scroll position kept within the image. False when
   --  there is no such image or box yet.
   function Cut_Full (Model : in out Window_Model) return Boolean is
      use type Files.Quick_Look.Content_Kind;
      Look : Quick_Look_State renames Model.Quick_Look;
      FW   : constant Natural := Look.Full_Width;
      FH   : constant Natural := Look.Full_Height;
   begin
      if not Look.Open or else not At_Own_Size (Model) or else Look.Content.Kind /= Files.Quick_Look.Image_Content
        or else FW = 0 or else FH = 0 or else Look.Box_Width = 0 or else Look.Box_Height = 0
        or else Guikit.Shared_Bytes.Length (Look.Full) /= Look.Source_Width * Look.Source_Height * 4
      then
         return False;
      end if;
      declare
         W : constant Positive := Natural'Min (FW, Look.Box_Width);
         H : constant Positive := Natural'Min (FH, Look.Box_Height);
         Part : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      begin
         if Look.Search.Reveal and then Match_Is_Here (Look) and then Look.Full_Page = Look.Content.Page then
            Scroll_To_Match (Look, W, H);
         end if;
         Look.Scroll_X := Natural'Min (Look.Scroll_X, FW - W);
         Look.Scroll_Y := Natural'Min (Look.Scroll_Y, FH - H);
         Part :=
           (if Part_Covers (Look)
            then Cut (Look.Part, Look.Part_Of.Width, Look.Scroll_X - Look.Part_Of.X, Look.Scroll_Y - Look.Part_Of.Y,
                      W, H)
            elsif Look.Source_Width = FW and then Look.Source_Height = FH
            then Cut (Look.Full, FW, Look.Scroll_X, Look.Scroll_Y, W, H)
            else Cut_Stretched
                   (Look.Full, Look.Source_Width, Look.Source_Height, FW, FH, Look.Scroll_X, Look.Scroll_Y, W, H));
         if Has_Marks (Look, Look.Full_Page) then
            Mark_Matches (Look, Part, Look.Scroll_X, Look.Scroll_Y, W, H, FW, FH);
         end if;
         Look.View := Guikit.Shared_Bytes.To_Shared (Part);
         Look.View_Width := W;
         Look.View_Height := H;
         return True;
      end;
   end Cut_Full;

   --  Cut the part shown out of an image at full size or zoomed in
   --  (Cut_Full); nothing to cut of a fitted one, but a document's page has
   --  its matches marked.
   procedure Cut_View (Model : in out Window_Model) is
      Look : Quick_Look_State renames Model.Quick_Look;
      IW   : constant Natural := Look.Content.Image_Width;
      IH   : constant Natural := Look.Content.Image_Height;
   begin
      Look.View := Guikit.Shared_Bytes.To_Shared (Guikit.Shared_Bytes.Byte_Vectors.Empty_Vector);
      Look.View_Width := 0;
      Look.View_Height := 0;
      Follow_Zoom (Look);
      if Cut_Full (Model) then
         return;
      elsif Look.Open and then Look.Content.Document then
         --  Drawn as large as it is shown already: only its matches are to
         --  be marked.
         if Has_Marks (Look, Look.Content.Image_Page)
           and then Guikit.Shared_Bytes.Length (Look.Content.Image_Pixels) = IW * IH * 4
         then
            declare
               Part : Guikit.Shared_Bytes.Byte_Vectors.Vector :=
                 Guikit.Shared_Bytes.To_Vector (Look.Content.Image_Pixels);
            begin
               Mark_Matches (Look, Part, 0, 0, IW, IH, IW, IH);
               Look.View := Guikit.Shared_Bytes.To_Shared (Part);
               Look.View_Width := IW;
               Look.View_Height := IH;
            end;
         end if;
      end if;
   end Cut_View;

   --  Show the page turned to if it was drawn ahead.
   procedure Show_Ahead (Model : in out Window_Model);

   --  Show a page of the document from its top, or from its end when it is
   --  drawn larger than the box. The page shown before stays until it is in.
   procedure Turn_To (Model : in out Window_Model; Page : Natural; From_End : Boolean := False) is
      Look   : Quick_Look_State renames Model.Quick_Look;
      Wanted : constant Positive := Positive'Max (1, Natural'Min (Page, Look.Content.Page_Count));
   begin
      if Look.Open and then Look.Content.Document and then Look.Content.Page_Count > 0
        and then Wanted /= Look.Content.Page
      then
         Touch_Header (Model);
         Look.Content.Page := Wanted;
         Look.From_End := From_End;
         Look.Selection := (others => <>);
         if not At_Own_Size (Model) then
            --  Not shown now, and of another page once it is.
            Look.Full := Guikit.Shared_Bytes.Empty;
            Look.Full_Width := 0;
            Look.Full_Height := 0;
            Look.Full_Page := 0;
         end if;
         Cut_View (Model);
         Show_Ahead (Model);
      end if;
   end Turn_To;

   --  Bring the match shown to the reader: a document's by turning to its
   --  page, a text's by the window (Match_Is_Unrevealed).
   procedure Show_Match (Model : in out Window_Model) is
      Search : Preview_Search_State renames Model.Quick_Look.Search;
   begin
      Search.Place := Search.Matches (Search.Current);
      Search.Reveal := True;
      if Model.Quick_Look.Content.Document then
         Turn_To (Model, Search.Place.Line);
         Cut_View (Model);
      end if;
   end Show_Match;

   --  Every place in Line_Count lines what is typed is found, by itself or as
   --  the expression it is.
   function Found_In
     (Search     : in out Preview_Search_State;
      Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String)
      return Guikit.Text_Preview.Match_Vectors.Vector
   is
      Text : constant String := To_String (Search.Edit.Text);
   begin
      if not Search.Pattern then
         return Guikit.Text_Preview.Find (Line_Count, Line, Text);
      end if;
      declare
         By_Expression : Files.Regexp_Search.Search := Files.Regexp_Search.Started (Text);

         procedure Next (Content : String; From : Positive; First : out Positive; Last : out Natural) is
         begin
            Files.Regexp_Search.Next (By_Expression, Content, From, First, Last);
         end Next;
      begin
         return Result : constant Guikit.Text_Preview.Match_Vectors.Vector :=
           Guikit.Text_Preview.Find (Line_Count, Line, Next'Access)
         do
            Search.Cut_Short := Search.Cut_Short or else By_Expression.Cut_Short;
         end return;
      end;
   end Found_In;

   --  Search the document's pages from From on, as they are read, and show
   --  the first match from the reader's place on once it is found: past the
   --  last page, the document's first.
   procedure Search_Pages (Model : in out Window_Model; From : Positive) is
      Look   : Quick_Look_State renames Model.Quick_Look;
      Search : Preview_Search_State renames Look.Search;

      function Page (Index : Positive) return String is (To_String (Look.Text (From + Index - 1).Text));
   begin
      if Length (Search.Edit.Text) = 0 then
         return;
      end if;
      Touch_Header (Model);
      for Found of Found_In (Search, Natural'Max (0, Natural (Look.Text.Length) - From + 1), Page'Access) loop
         Search.Matches.Append
           (Guikit.Text_Preview.Match'(Line => From + Found.Line - 1, First => Found.First, Last => Found.Last));
      end loop;
      if Search.Current = 0 then
         for Index in 1 .. Natural (Search.Matches.Length) loop
            if Search.Matches (Index).Line > Search.Place.Line
              or else (Search.Matches (Index).Line = Search.Place.Line
                       and then Search.Matches (Index).First >= Search.Place.First)
            then
               Search.Current := Index;
               exit;
            end if;
         end loop;
         if Search.Current = 0 and then Look.Text_Done and then not Search.Matches.Is_Empty then
            Search.Current := 1;
         end if;
         if Search.Current > 0 and then Search.Follow then
            Show_Match (Model);
         end if;
      end if;
      Cut_View (Model);
   end Search_Pages;

   --  Search the text shown for the field's, from the match shown on
   --  (Search.Place), and have the window scroll to it.
   procedure Search_Again (Model : in out Window_Model) is
      Look   : Quick_Look_State renames Model.Quick_Look;
      Search : Preview_Search_State renames Look.Search;

      function Line (Index : Positive) return String is (To_String (Look.Content.Text_Lines (Index)));
   begin
      Search.Matches.Clear;
      Search.Cut_Short := False;
      Search.Current := 0;
      Search.Reveal := False;
      if Look.Open and then Look.Content.Document then
         --  From the page the reader is on.
         if Search.Place.Line /= Look.Content.Page then
            Search.Place := (Line => Look.Content.Page, First => 1, Last => 0);
         end if;
         Cut_View (Model);
         if Is_Searchable (Model) then
            Search_Pages (Model, From => 1);
         end if;
         return;
      end if;
      if not Is_Searchable (Model) or else Length (Search.Edit.Text) = 0 then
         return;
      end if;
      Search.Matches := Found_In (Search, Look.Content.Text_Lines.Length, Line'Access);
      for Index in 1 .. Natural (Search.Matches.Length) loop
         if Search.Matches (Index).Line > Search.Place.Line
           or else (Search.Matches (Index).Line = Search.Place.Line
                    and then Search.Matches (Index).First >= Search.Place.First)
         then
            Search.Current := Index;
            exit;
         end if;
      end loop;
      if Search.Current = 0 and then not Search.Matches.Is_Empty then
         Search.Current := 1;
      end if;
      if Search.Current > 0 then
         Show_Match (Model);
      end if;
   end Search_Again;

   --  True when a full-size image is shown, cut to the box: View is drawn
   --  at its own size, Full_Width, Full_Height, Scroll_X and Scroll_Y place
   --  it for the scroll bars.
   function Shown_Full_Size (Model : Window_Model) return Boolean;

   procedure Open
     (Model   : in out Window_Model;
      Content : Files.Quick_Look.Quick_Look_Content)
   is
      --  The zoom stays while the files are flipped through, and over a
      --  refresh's closing and opening (Reset_Quick_Look keeps it).
      Zoom : constant Positive := Model.Quick_Look.Zoom;
      Old  : constant Quick_Look_State := Model.Quick_Look;

      --  Have the search find what the content search found in the item, from
      --  there on, unless another text was typed.
      procedure Look_For_Found (Found : Files.Types.Text_Place) is
         Search : Preview_Search_State renames Model.Quick_Look.Search;
      begin
         if Search.Edit.Text /= Search.Given then
            return;
         end if;
         Search.Given := (if Found.Number > 0 then Found.Match else Null_Unbounded_String);
         Search.Edit := (Text => Search.Given, others => <>);
         if Found.Number > 0 then
            --  The words as the file has them.
            Search.Pattern := False;
         end if;
         if Found.Number > 0 and then Found.On_Page = Content.Document then
            if Content.Document then
               Model.Quick_Look.Content.Page := Found.Number;
               Search.Place.Line := Found.Number;
            elsif Found.Number >= Content.First_Line then
               Search.Place.Line := Found.Number - Content.First_Line + 1;
            end if;
         end if;
      end Look_For_Found;
   begin
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      Model.Slide_Since := Ada.Real_Time.Clock;
      Model.Quick_Look :=
        (Open => True, Path => Selected_Item (Model).Full_Path, Content => Content, Zoom => Zoom,
         Full_Size => Old.Full_Size, Box_Width => Old.Box_Width, Box_Height => Old.Box_Height,
         Search => Old.Search, others => <>);
      --  The same file, closed and opened by a refresh, goes on as it was.
      if Length (Old.Kept) > 0 and then Old.Kept = File_Key (Model.Quick_Look) then
         Model.Quick_Look.Scroll := Old.Scroll;
         Model.Quick_Look.Full := Old.Full;
         Model.Quick_Look.Full_Own := Old.Full_Own;
         Model.Quick_Look.Source_Width := Old.Source_Width;
         Model.Quick_Look.Source_Height := Old.Source_Height;
         Model.Quick_Look.Full_Width := Old.Full_Width;
         Model.Quick_Look.Full_Height := Old.Full_Height;
         Model.Quick_Look.Full_Page := Old.Full_Page;
         Model.Quick_Look.Full_Box_Width := Old.Full_Box_Width;
         Model.Quick_Look.Full_Box_Height := Old.Full_Box_Height;
         Model.Quick_Look.Scroll_X := Old.Scroll_X;
         Model.Quick_Look.Scroll_Y := Old.Scroll_Y;
         Model.Quick_Look.Text := Old.Text;
         Model.Quick_Look.Text_Done := Old.Text_Done;
         Model.Quick_Look.Page_Text := Old.Page_Text;
         Model.Quick_Look.Page_Text_Of := Old.Page_Text_Of;
         if not Content.Document or else Old.Selection.Shown.From.Line = Content.Page then
            Model.Quick_Look.Selection := Old.Selection;
         end if;
      end if;
      Cut_View (Model);
      --  The search goes on in the next file, from its start; the same file
      --  read again keeps the match shown.
      if Model.Quick_Look.Search.Path /= Model.Quick_Look.Path or else not Model.Preview_Window then
         Model.Quick_Look.Search.Path := Model.Quick_Look.Path;
         Model.Quick_Look.Search.Place := (others => <>);
         Model.Quick_Look.Search.Follow := True;
         Look_For_Found (Selected_Item (Model).Found);
      else
         Model.Quick_Look.Search.Follow := False;
      end if;
      if Is_Searchable (Model) and then Model.Quick_Look.Search.Focused then
         Model.Focus_Value := Files.UI_Types.Focus_Preview_Search;
      elsif Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
      --  The regexp helper over it goes on with the new text, if there is one.
      if Model.Preview_Window and then Model.Regexp_Helper.Open then
         if Is_Searchable (Model) then
            Model.Regexp_Helper.Listed := False;
            Model.Focus_Value := Files.UI_Types.Focus_Regexp_Helper;
         else
            Files.Model.Support.Close_Regexp_Helper (Model);
         end if;
      end if;
      Search_Again (Model);
   end Open;

   --  How close to an image's own size the slider snaps to it, in percent of
   --  that size: some three pixels of the slider's track to each side.
   Snap_Percent : constant := 10;

   --  Zoom to a percentage, held to the limits, leaving full size.
   procedure Set_Zoom (Model : in out Window_Model; Percent : Positive);

   --  The percentage of the fitted image at which it has its own size, one
   --  image pixel to one screen pixel; 0 where that is not known, and for
   --  anything but an image.
   function Own_Size_Zoom (Look : Quick_Look_State) return Natural is
      use type Files.Quick_Look.Content_Kind;
      Content : Files.Quick_Look.Quick_Look_Content renames Look.Content;
   begin
      if not Look.Open or else Content.Kind /= Files.Quick_Look.Image_Content or else Content.Document
        or else Content.Source_Width = 0 or else Content.Image_Width = 0 or else Content.Image_Height = 0
        or else Look.Box_Width = 0 or else Look.Box_Height = 0
      then
         return 0;
      end if;
      declare
         Scale  : constant Float :=
           Float'Min (Float (Look.Box_Width) / Float (Content.Image_Width),
                      Float (Look.Box_Height) / Float (Content.Image_Height));
         Fitted : constant Float := Float (Natural'Max (Content.Image_Width, Content.Image_Height)) * Scale;
      begin
         return
           Natural
             (Float'Min
                (100_000.0,
                 100.0 * Float (Natural'Max (Content.Source_Width, Content.Source_Height)) / Fitted));
      end;
   end Own_Size_Zoom;

   procedure Zoom_By
     (Model : in out Window_Model;
      Steps : Integer;
      Held  : Boolean := False;
      At_X  : Integer := 0;
      At_Y  : Integer := 0)
   is
      Look : Quick_Look_State renames Model.Quick_Look;

      --  The zoom of what is seen: at full size, how large that is of the
      --  fitted image or page, whatever the zoom was before.
      function Seen return Positive is

         function Percent (Side, Box : Natural) return Long_Long_Integer is
           ((Long_Long_Integer (Side) * 100 + Long_Long_Integer (Box) / 2) / Long_Long_Integer (Box));
      begin
         if not Look.Full_Size or else Look.Full_Width = 0 or else Look.Full_Height = 0
           or else Look.Box_Width = 0 or else Look.Box_Height = 0
         then
            return Shown_Zoom (Model);
         end if;
         return Positive
           (Long_Long_Integer'Max
              (1,
               Long_Long_Integer'Min
                 (100_000,
                  Long_Long_Integer'Max
                    (Percent (Look.Full_Width, Look.Box_Width), Percent (Look.Full_Height, Look.Box_Height)))));
      end Seen;

      From  : constant Positive := Seen;
      --  The last level not above it, 0 below the first.
      Level : Natural := 0;
   begin
      if not Look.Open or else (Steps > 0 and then From >= Zoom_Levels (Zoom_Levels'Last)) then
         return;
      end if;
      for Index in Zoom_Levels'Range loop
         if Zoom_Levels (Index) <= From then
            Level := Index;
         end if;
      end loop;
      --  From between two levels, or past the last, a step out goes to the
      --  lower of them.
      if Steps < 0 and then Level > 0 and then Zoom_Levels (Level) < From then
         Level := Level + 1;
      end if;
      Model.Quick_Look.Hold := Held;
      Model.Quick_Look.Hold_X := At_X;
      Model.Quick_Look.Hold_Y := At_Y;
      Set_Zoom
        (Model,
         (if Steps = Integer'First then 100
          else Zoom_Levels
            (Integer'Max
               (Zoom_Levels'First,
                Integer'Min (Zoom_Levels'Last, Level + Integer'Max (-20, Integer'Min (20, Steps)))))));
      Model.Quick_Look.Hold := False;
   end Zoom_By;

   procedure Zoom_To (Model : in out Window_Model; Percent : Positive; Snap : Boolean := True) is
      Own : constant Natural := Own_Size_Zoom (Model.Quick_Look);
   begin
      if Snap and then Own in Files.Quick_Look.Least_Zoom .. Files.Quick_Look.Most_Zoom
        and then abs (Percent - Own) * 100 <= Own * Snap_Percent
      then
         if not Model.Quick_Look.Full_Size then
            Toggle_Full_Size (Model);
         end if;
      else
         Set_Zoom (Model, Percent);
      end if;
   end Zoom_To;

   procedure Set_Zoom (Model : in out Window_Model; Percent : Positive) is
      Look   : Quick_Look_State renames Model.Quick_Look;
      Wanted : constant Positive :=
        Positive'Max (Files.Quick_Look.Least_Zoom, Positive'Min (Files.Quick_Look.Most_Zoom, Percent));
   begin
      if not Look.Open then
         return;
      end if;
      --  A zoom leaves full size: the image is fitted, and zoomed.
      if Look.Full_Size then
         Look.Full_Size := False;
         Touch_Header (Model);
         Cut_View (Model);
      elsif Look.Zoom <= 100 and then Wanted > 100 then
         --  From the whole of it, not from where it was once zoomed.
         if Look.Full_Own then
            Start_Fitted (Look);
         else
            Look.Full_Width := 0;
            Look.Full_Height := 0;
         end if;
      end if;
      if Wanted /= Look.Zoom then
         Touch_Header (Model);
         Look.Zoom := Wanted;
         Cut_View (Model);
      end if;
   end Set_Zoom;

   function Shown_Zoom (Model : Window_Model) return Positive is
     (if Full_Size (Model) and then Own_Size_Zoom (Model.Quick_Look) > 0
      then Own_Size_Zoom (Model.Quick_Look)
      else Zoom (Model));

   function Zoom (Model : Window_Model) return Positive is
     (if Model.Quick_Look.Open then Model.Quick_Look.Zoom else 100);

   function Text_Zoom (Model : Window_Model) return Positive is
      use type Files.Quick_Look.Content_Kind;
   begin
      return
        (if Model.Preview_Window and then Model.Quick_Look.Open
           and then Model.Quick_Look.Content.Kind = Files.Quick_Look.Text_Content
         then Model.Quick_Look.Zoom
         else 100);
   end Text_Zoom;

   procedure Pan (Model : in out Window_Model; Right : Integer; Down : Integer) is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if Look.Content.Document then
         if not At_Own_Size (Model) then
            Turn_To (Model, Natural'Max (1, Look.Content.Page + Integer'Max (-1, Integer'Min (1, Down))));
            return;
         elsif Look.Full_Page /= Look.Content.Page then
            --  The page turned to is not in yet: it is not run past.
            return;
         elsif Down > 0 and then Look.Scroll_Y + Look.View_Height >= Look.Full_Height then
            Turn_To (Model, Look.Content.Page + 1);
            return;
         elsif Down < 0 and then Look.Scroll_Y = 0 then
            Turn_To (Model, Natural'Max (1, Look.Content.Page - 1), From_End => True);
            return;
         end if;
      end if;
      if Shown_Full_Size (Model) then
         declare
            Was_X : constant Natural := Look.Scroll_X;
            Was_Y : constant Natural := Look.Scroll_Y;
            Clamp : constant Integer := 64;
            DX    : constant Integer :=
              Integer'Max (-Clamp, Integer'Min (Clamp, Right)) * Integer'Max (1, Look.View_Width / 8);
            DY    : constant Integer :=
              Integer'Max (-Clamp, Integer'Min (Clamp, Down)) * Integer'Max (1, Look.View_Height / 8);
         begin
            Look.Scroll_X := Natural (Integer'Max (0, Integer (Look.Scroll_X) + DX));
            Look.Scroll_Y := Natural (Integer'Max (0, Integer (Look.Scroll_Y) + DY));
            Cut_View (Model);
            if Look.Scroll_X /= Was_X or else Look.Scroll_Y /= Was_Y then
               Touch_Header (Model);
            end if;
         end;
      end if;
   end Pan;

   procedure Toggle_Full_Size (Model : in out Window_Model) is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      Touch_Header (Model);
      Look.Full_Size := not Look.Full_Size;
      --  At full size, from the middle; fitted again, at the zoom it had.
      if Look.Full_Size and then not Look.Content.Document then
         if Look.Full_Own then
            Look.Full_Width := Look.Source_Width;
            Look.Full_Height := Look.Source_Height;
         else
            --  Not here yet: fitted until it is.
            Look.Full_Width := 0;
            Look.Full_Height := 0;
         end if;
         Look.Scroll_X := Natural'Max (0, Look.Full_Width - Look.Box_Width) / 2;
         Look.Scroll_Y := Natural'Max (0, Look.Full_Height - Look.Box_Height) / 2;
      end if;
      Cut_View (Model);
   end Toggle_Full_Size;

   function Full_Size (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open and then Model.Quick_Look.Full_Size);

   function Shows_Image (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open
      and then Files.Quick_Look."=" (Model.Quick_Look.Content.Kind, Files.Quick_Look.Image_Content));

   function Wanted_Image (Model : Window_Model) return Image_Wanted is
      Look : Quick_Look_State renames Model.Quick_Look;
      Here : constant Natural :=
        Natural'Max (Look.Decoded_Side, Natural'Max (Look.Content.Image_Width, Look.Content.Image_Height));
      Own  : constant Natural := Natural'Max (Look.Content.Source_Width, Look.Content.Source_Height);
      --  A drawing, decoded larger than it says it is, is sharp at any size.
      Drawing : constant Boolean :=
        Own in 1 .. Natural'Max (Look.Content.Image_Width, Look.Content.Image_Height) - 1;
      Width   : Natural := Look.Content.Image_Width;
      Height  : Natural := Look.Content.Image_Height;
      Shown   : Natural;
   begin
      if not Shows_Image (Model) or else Look.Content.Document then
         return (others => <>);
      elsif Full_Size (Model) then
         return (Wanted => not Look.Full_Own, Side => Files.Quick_Look.Own_Side);
      elsif not Has_Fitted (Look.Content) or else Look.Box_Width = 0 or else Look.Box_Height = 0
        or else (Look.Full_Own and then Look.Zoom > 100)
        or else Own = 0 or else (not Drawing and then Own <= Here)
      then
         return (others => <>);
      end if;
      Page_Size (Look, Width, Height);
      Shown := Natural'Max (Width, Height);
      if Shown <= Here then
         return (others => <>);
      elsif Shown <= Files.Quick_Look.Largest_Side / 2 then
         return (Wanted => True, Side => Files.Quick_Look.Largest_Side / 2);
      elsif Shown <= Files.Quick_Look.Largest_Side or else Drawing or else Own <= Files.Quick_Look.Largest_Side then
         return (Wanted => Here < Files.Quick_Look.Largest_Side, Side => Files.Quick_Look.Largest_Side);
      else
         return (Wanted => True, Side => Files.Quick_Look.Own_Side);
      end if;
   end Wanted_Image;

   function Shows_Pages (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open and then Model.Quick_Look.Content.Document
      and then Model.Quick_Look.Content.Page_Count > 0);

   --  Whether the page drawn ahead is the one Wanted asks for.
   function Is_Ahead (Look : Quick_Look_State; Wanted : Page_Wanted) return Boolean is
     (Look.Ahead_Page = Wanted.Page and then Look.Ahead_Own = Wanted.Own_Size
      and then Look.Ahead_Box_Width = Wanted.Width and then Look.Ahead_Box_Height = Wanted.Height);

   function Shows_Text (Look : Quick_Look_State) return Boolean is
     (Files.Quick_Look."=" (Look.Content.Kind, Files.Quick_Look.Text_Content));

   --  Whether a book is previewed that has both a cover and a text.
   function Has_Cover_And_Text (Look : Quick_Look_State) return Boolean is
     (Look.Open and then Look.Content.Holds = Files.File_System_Types.Book_Text and then Look.Content.Embedded
      and then not Look.Content.Text_Lines.Is_Empty);

   --  Show a book's text, from its start, or its cover again.
   procedure Show_Book (Model : in out Window_Model; Text : Boolean) is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if Has_Cover_And_Text (Look) and then Shows_Text (Look) /= Text then
         Touch_Header (Model);
         Look.Content.Kind := (if Text then Files.Quick_Look.Text_Content else Files.Quick_Look.Image_Content);
         Look.Scroll := 0;
         Look.Max_Scroll := 0;
         Look.Selection := (others => <>);
         if not Text and then Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
            Model.Focus_Value := Files.UI_Types.Focus_None;
         end if;
         Search_Again (Model);
         Cut_View (Model);
      end if;
   end Show_Book;

   function Can_Turn (Model : Window_Model; Forward : Boolean) return Boolean is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      return
        (if Shows_Pages (Model)
         then (if Forward then Look.Content.Page < Look.Content.Page_Count else Look.Content.Page > 1)
         else Has_Cover_And_Text (Look) and then Shows_Text (Look) /= Forward);
   end Can_Turn;

   procedure Turn_Page (Model : in out Window_Model; Forward : Boolean) is
   begin
      if Shows_Pages (Model) then
         Turn_To (Model, Natural'Max (1, Model.Quick_Look.Content.Page + (if Forward then 1 else -1)));
      else
         Show_Book (Model, Text => Forward);
      end if;
   end Turn_Page;

   function Wants_Held_Text (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open and then Model.Quick_Look.Content.Holds /= Files.File_System_Types.No_Text
      and then not Model.Quick_Look.Content.Held_Read);

   procedure Set_Held_Text
     (Model     : in out Window_Model;
      Path      : String;
      Lines     : Guikit.Text_Lines.List;
      Truncated : Boolean;
      Entries   : Natural)
   is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if not Wants_Held_Text (Model) or else To_String (Look.Content.Image_Path) /= Path then
         return;
      end if;
      Look.Content.Held_Read := True;
      if Lines.Is_Empty then
         return;
      end if;
      Touch_Header (Model);
      Look.Content.Text_Lines := Lines;
      Look.Content.Text_Truncated := Truncated;
      Look.Content.Entry_Count := Entries;
      if not Has_Cover_And_Text (Look) then
         Look.Content.Kind := Files.Quick_Look.Text_Content;
         Search_Again (Model);
         Cut_View (Model);
      elsif Length (Look.Search.Given) > 0 and then Look.Search.Edit.Text = Look.Search.Given then
         --  What a content search found is in the text.
         Show_Book (Model, Text => True);
      end if;
   end Set_Held_Text;

   --  What to draw Page for, whole: for the box at the zoom, or at its own
   --  size.
   function Whole_Page (Model : Window_Model; Page : Natural) return Page_Wanted is
      Look : Quick_Look_State renames Model.Quick_Look;

      function Zoomed (Side : Natural) return Natural is
        (Natural'Max (1, Natural'Min (Max_Page_Side, Natural'Min (Side, Max_Page_Side) * Look.Zoom / 100)));
   begin
      return
        (Page     => Page,
         Own_Size => At_Own_Size (Model),
         Width    => (if Look.Full_Size then 0 else Zoomed (Look.Box_Width)),
         Height   => (if Look.Full_Size then 0 else Zoomed (Look.Box_Height)),
         others   => <>);
   end Whole_Page;

   --  The part of the page to draw sharp: what the box shows and a quarter
   --  of it on every side, when the whole page is stretched to be shown.
   function Wanted_Part (Look : Quick_Look_State) return Files.Document_Text.Page_Part is
      Across : constant Natural := Natural'Min (Look.Full_Width, Look.Box_Width);
      Down   : constant Natural := Natural'Min (Look.Full_Height, Look.Box_Height);
      Left   : constant Natural := Natural'Max (0, Look.Scroll_X - Across / 4);
      Top    : constant Natural := Natural'Max (0, Look.Scroll_Y - Down / 4);
   begin
      if Look.Full_Width <= Look.Source_Width + 1 or else Look.Full_Page /= Look.Content.Page
        or else Guikit.Shared_Bytes.Is_Empty (Look.Full) or else Part_Covers (Look)
      then
         return (others => <>);
      end if;
      return
        (Full_Width  => Look.Full_Width,
         Full_Height => Look.Full_Height,
         X           => Left,
         Y           => Top,
         Width       => Natural'Min (Look.Full_Width, Look.Scroll_X + Across + Across / 4) - Left,
         Height      => Natural'Min (Look.Full_Height, Look.Scroll_Y + Down + Down / 4) - Top);
   end Wanted_Part;

   function Wanted_Page (Model : Window_Model) return Page_Wanted is
      Look  : Quick_Look_State renames Model.Quick_Look;
      Whole : Page_Wanted;
   begin
      if not Look.Open or else not Look.Content.Document or else Look.Box_Width = 0 or else Look.Box_Height = 0 then
         return (others => <>);
      end if;
      Whole := Whole_Page (Model, Look.Content.Page);
      if (if Whole.Own_Size
          then Look.Full_Page = Look.Content.Page and then Look.Full_Box_Width = Whole.Width
               and then Look.Full_Box_Height = Whole.Height
          else Look.Content.Image_Page = Look.Content.Page and then Look.Content.Image_Box_Width = Whole.Width
               and then Look.Content.Image_Box_Height = Whole.Height)
      then
         if Whole.Own_Size and then not Look.Full_Size then
            Whole.Part := Wanted_Part (Look);
         end if;
         if Whole.Part.Width = 0 then
            return (others => <>);
         end if;
      end if;
      return Whole;
   end Wanted_Page;

   function Wanted_Ahead (Model : Window_Model) return Page_Wanted is
      Look  : Quick_Look_State renames Model.Quick_Look;
      Whole : Page_Wanted;
   begin
      if not Shows_Pages (Model) or else Look.Box_Width = 0 or else Look.Box_Height = 0
        or else Look.Content.Page >= Look.Content.Page_Count or else Wanted_Page (Model).Page > 0
      then
         return (others => <>);
      end if;
      Whole := Whole_Page (Model, Look.Content.Page + 1);
      return (if Is_Ahead (Look, Whole) then (others => <>) else Whole);
   end Wanted_Ahead;

   procedure Set_Page
     (Model      : in out Window_Model;
      Path       : String;
      Wanted     : Page_Wanted;
      Page_Count : Natural;
      Pixels     : Guikit.Shared_Bytes.Bytes;
      Width      : Natural;
      Height     : Natural)
   is
      Look : Quick_Look_State renames Model.Quick_Look;

      --  How large the page is shown.
      Shown_Width  : Natural := Width;
      Shown_Height : Natural := Height;
   begin
      if not Look.Open or else not Look.Content.Document or else To_String (Look.Content.Image_Path) /= Path then
         return;
      end if;
      if Page_Count > 0 and then Wanted.Page = Look.Content.Page + 1 then
         --  Drawn ahead: nothing of it is shown yet.
         Look.Ahead := Pixels;
         Look.Ahead_Page := Wanted.Page;
         Look.Ahead_Own := Wanted.Own_Size;
         Look.Ahead_Width := Width;
         Look.Ahead_Height := Height;
         Look.Ahead_Box_Width := Wanted.Width;
         Look.Ahead_Box_Height := Wanted.Height;
         return;
      elsif Wanted.Part.Width > 0 and then Page_Count > 0 then
         Look.Part := Pixels;
         Look.Part_Page := Wanted.Page;
         Look.Part_Of := Wanted.Part;
         if Width /= Wanted.Part.Width or else Height /= Wanted.Part.Height then
            --  It cannot be drawn: the page stays as it is, and is not asked
            --  for again at this place.
            Look.Part := Guikit.Shared_Bytes.To_Shared
              (Cut_Stretched
                 (Look.Full, Look.Source_Width, Look.Source_Height, Wanted.Part.Full_Width, Wanted.Part.Full_Height,
                  Wanted.Part.X, Wanted.Part.Y, Wanted.Part.Width, Wanted.Part.Height));
         end if;
         Touch_Header (Model);
         Cut_View (Model);
         return;
      end if;
      Touch_Header (Model);
      if Page_Count = 0 then
         --  No document that can be read: what is known of the file instead.
         Look.Content.Document := False;
         Look.Content.Kind := Files.Quick_Look.Info_Content;
         if Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
            Model.Focus_Value := Files.UI_Types.Focus_None;
         end if;
         return;
      end if;
      Look.Content.Page_Count := Page_Count;
      if Look.Content.Page > Page_Count then
         --  Written again with fewer pages.
         Look.Content.Page := Page_Count;
      elsif Guikit.Shared_Bytes.Is_Empty (Pixels) then
         --  A page that cannot be drawn is shown as empty.
         Look.Content.Image_Pixels := Pixels;
         Look.Full_Width := 0;
         Look.Full_Page := Wanted.Page;
         Look.Full_Box_Width := Wanted.Width;
         Look.Full_Box_Height := Wanted.Height;
         Look.Content.Image_Page := Wanted.Page;
         Look.Content.Image_Box_Width := Wanted.Width;
         Look.Content.Image_Box_Height := Wanted.Height;
      elsif Wanted.Own_Size then
         Page_Size (Look, Shown_Width, Shown_Height);
         if Look.Full_Page = Wanted.Page and then Look.Full_Width > 0 then
            Show_At (Look, Shown_Width, Shown_Height);
         else
            if Look.Full_Width = 0 then
               Look.Scroll_X := Natural'Max (0, Shown_Width - Look.Box_Width) / 2;
            end if;
            Look.Scroll_Y := (if Look.From_End then Shown_Height else 0);
         end if;
         Look.From_End := False;
         Look.Full := Pixels;
         Look.Full_Width := Shown_Width;
         Look.Full_Height := Shown_Height;
         Look.Source_Width := Width;
         Look.Source_Height := Height;
         Look.Full_Page := Wanted.Page;
         Look.Full_Box_Width := Wanted.Width;
         Look.Full_Box_Height := Wanted.Height;
      else
         Look.Content.Image_Pixels := Pixels;
         Look.Content.Image_Width := Width;
         Look.Content.Image_Height := Height;
         Look.Content.Image_Page := Wanted.Page;
         Look.Content.Image_Box_Width := Wanted.Width;
         Look.Content.Image_Box_Height := Wanted.Height;
      end if;
      Cut_View (Model);
   end Set_Page;

   procedure Show_Ahead (Model : in out Window_Model) is
      Look   : Quick_Look_State renames Model.Quick_Look;
      Wanted : constant Page_Wanted := Wanted_Page (Model);
   begin
      if Wanted.Page > 0 and then Wanted.Part.Width = 0 and then Is_Ahead (Look, Wanted) then
         Set_Page
           (Model, To_String (Look.Content.Image_Path), Wanted, Look.Content.Page_Count, Look.Ahead,
            Look.Ahead_Width, Look.Ahead_Height);
         Look.Ahead := Guikit.Shared_Bytes.Empty;
         Look.Ahead_Page := 0;
      end if;
   end Show_Ahead;

   --  The text a search has read of a document at most, in bytes: past any
   --  book, and short of what a runaway file would take.
   Max_Text_Bytes : constant := 16_000_000;

   --  The next page a search has not read; 0 when it has all.
   function Wanted_By_Search (Model : Window_Model) return Natural is
     (if Shows_Pages (Model) and then Is_Searchable (Model) and then not Model.Quick_Look.Text_Done
        and then Length (Model.Quick_Look.Search.Edit.Text) > 0
      then Natural (Model.Quick_Look.Text.Length) + 1
      else 0);

   function Wanted_Text (Model : Window_Model) return Natural is
     (if Shows_Pages (Model) and then Is_Searchable (Model)
        and then Model.Quick_Look.Content.Page > Natural (Model.Quick_Look.Text.Length)
        and then Model.Quick_Look.Page_Text_Of /= Model.Quick_Look.Content.Page
      then Model.Quick_Look.Content.Page
      else Wanted_By_Search (Model));

   procedure Add_Text
     (Model      : in out Window_Model;
      Path       : String;
      First_Page : Positive;
      Pages      : Files.Document_Text.Page_Vectors.Vector)
   is
      Look  : Quick_Look_State renames Model.Quick_Look;
      Bytes : Natural := 0;
   begin
      if not Shows_Pages (Model) or else To_String (Look.Content.Image_Path) /= Path then
         return;
      end if;
      if First_Page = Look.Content.Page then
         --  A page that cannot be read has no text.
         Look.Page_Text := (if Pages.Is_Empty then (others => <>) else Pages.First_Element);
         Look.Page_Text_Of := First_Page;
         Touch_Header (Model);
      end if;
      if First_Page = Natural (Look.Text.Length) + 1 then
         Look.Text.Append (Pages);
         for Page of Look.Text loop
            Bytes := Bytes + Length (Page.Text);
         end loop;
         Look.Text_Done :=
           Pages.Is_Empty
           or else Natural (Look.Text.Length) >= Look.Content.Page_Count
           or else Bytes > Max_Text_Bytes;
         Search_Pages (Model, From => First_Page);
      end if;
   end Add_Text;

   procedure Set_Full_Image
     (Model  : in out Window_Model;
      Path   : String;
      Pixels : Guikit.Shared_Bytes.Bytes;
      Width  : Natural;
      Height : Natural)
   is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if Look.Open and then To_String (Look.Content.Image_Path) = Path
        and then Width > 0 and then Height > 0
        and then Guikit.Shared_Bytes.Length (Pixels) = Width * Height * 4
      then
         Touch_Header (Model);
         Look.Full := Pixels;
         Look.Full_Own := True;
         Look.Source_Width := Width;
         Look.Source_Height := Height;
         if Look.Full_Size or else Look.Full_Width = 0 then
            --  Shown from its middle.
            Look.Full_Width := Width;
            Look.Full_Height := Height;
            Look.Scroll_X := Natural'Max (0, Width - Look.Box_Width) / 2;
            Look.Scroll_Y := Natural'Max (0, Height - Look.Box_Height) / 2;
         end if;
         Cut_View (Model);
      end if;
   end Set_Full_Image;

   procedure Set_Box (Model : in out Window_Model; Width : Natural; Height : Natural) is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if Width /= Look.Box_Width or else Height /= Look.Box_Height then
         Look.Box_Width := Width;
         Look.Box_Height := Height;
         if At_Own_Size (Model) and then Look.Full_Width > 0 then
            Touch_Header (Model);
            Cut_View (Model);
         end if;
      end if;
   end Set_Box;

   procedure Scroll_Full_To (Model : in out Window_Model; Across : Boolean; Position : Natural) is
      Look  : Quick_Look_State renames Model.Quick_Look;
      Was_X : constant Natural := Look.Scroll_X;
      Was_Y : constant Natural := Look.Scroll_Y;
   begin
      if Shown_Full_Size (Model) then
         if Across then
            Look.Scroll_X := Position;
         else
            Look.Scroll_Y := Position;
         end if;
         Cut_View (Model);
         if Look.Scroll_X /= Was_X or else Look.Scroll_Y /= Was_Y then
            Touch_Header (Model);
         end if;
      end if;
   end Scroll_Full_To;

   function Shown_Full_Size (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open and then At_Own_Size (Model) and then Model.Quick_Look.Full_Width > 0
      and then Model.Quick_Look.View_Width > 0);

   function Full_Width (Model : Window_Model) return Natural is
     (if Shown_Full_Size (Model) then Model.Quick_Look.Full_Width else 0);

   function Full_Height (Model : Window_Model) return Natural is
     (if Shown_Full_Size (Model) then Model.Quick_Look.Full_Height else 0);

   function Scroll_X (Model : Window_Model) return Natural is (Model.Quick_Look.Scroll_X);

   function Scroll_Y (Model : Window_Model) return Natural is (Model.Quick_Look.Scroll_Y);

   function Zoomed_In (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open and then Model.Quick_Look.View_Width > 0);

   function View_Pixels (Model : Window_Model) return Guikit.Shared_Bytes.Bytes is (Model.Quick_Look.View);

   function View_Width (Model : Window_Model) return Natural is (Model.Quick_Look.View_Width);

   function View_Height (Model : Window_Model) return Natural is (Model.Quick_Look.View_Height);

   procedure Close
     (Model : in out Window_Model)
     renames Files.Model.Support.Close_Quick_Look;

   procedure Detach
     (Source : in out Window_Model;
      Target : in out Window_Model)
   is
      State : constant Quick_Look_State := Source.Quick_Look;
      Path  : constant String := To_String (Source.Current_Path_Value);
   begin
      Initialize (Target, Path, Source.Items, To_String (Source.Home_Path_Value), Source.View_Value);
      --  The previewed item selected, as it was in Source: set here, since
      --  a selection made once the preview is open would close it.
      for Index in Target.Items.First_Index .. Target.Items.Last_Index loop
         if Target.Items (Index).Full_Path = State.Path then
            Target.Selected_Item_Index := Index;
            Target.Selected_Item_Indexes.Clear;
            Target.Selected_Item_Indexes.Append (Index);
            exit;
         end if;
      end loop;
      Invalidate_Visible (Target);
      Target.Quick_Look := State;
      Target.Quick_Look.Open := True;
      Target.Preview_Window := True;
      Target.Preview_Origin := Source.Current_Path_Value;
      Target.Slideshow := Source.Slideshow;
      Target.Slide_Since := Ada.Real_Time.Clock;
      --  The preview fills the screen, not the window it was opened from.
      if Source.Slideshow then
         Target.Full_Screen_Value := Source.Full_Screen_Value;
         Source.Full_Screen_Value := False;
      end if;
      Touch_Header (Target);
      --  Only a window of its own has the search.
      Search_Again (Target);
      Close (Source);
   end Detach;

   procedure Ask_Text_Window (Model : in out Window_Model; Work : String) is
   begin
      Model.Text_Work := To_Unbounded_String (Work);
   end Ask_Text_Window;

   function Take_Text_Work (Model : in out Window_Model) return String is
      Work : constant String := To_String (Model.Text_Work);
   begin
      Model.Text_Work := Null_Unbounded_String;
      return Work;
   end Take_Text_Work;

   procedure Set_Slideshow (Model : in out Window_Model; On : Boolean) is
   begin
      Model.Slideshow := On;
      Model.Slide_Since := Ada.Real_Time.Clock;
      Touch_Header (Model);
   end Set_Slideshow;

   function In_Slideshow (Model : Window_Model) return Boolean is
     (Model.Slideshow and then Model.Quick_Look.Open);

   function Slide_Is_Due (Model : Window_Model; Now : Ada.Real_Time.Time) return Boolean is
     (In_Slideshow (Model)
      and then Files.Timing.Elapsed (Now, Model.Slide_Since, Ada.Real_Time.To_Time_Span (Slide_Time))
      and then not Wanted_Image (Model).Wanted);

   function Is_Window (Model : Window_Model) return Boolean is (Model.Preview_Window);

   function Left_Origin (Model : Window_Model) return Boolean is
     (Model.Preview_Window and then Model.Current_Path_Value /= Model.Preview_Origin);

   procedure Become_Browser (Model : in out Window_Model) is
   begin
      Model.Preview_Window := False;
      Touch_Header (Model);
   end Become_Browser;

   procedure Set_Image
     (Model       : in out Window_Model;
      Path        : String;
      Pixels      : Guikit.Shared_Bytes.Bytes;
      Width       : Natural;
      Height      : Natural;
      Source_Width  : Natural;
      Source_Height : Natural;
      Side          : Natural := 0) is
   begin
      if Model.Quick_Look.Open
        and then To_String (Model.Quick_Look.Content.Image_Path) = Path
      then
         Support.Touch_Header (Model);
         Model.Quick_Look.Content.Image_Pixels := Pixels;
         Model.Quick_Look.Content.Image_Width := Width;
         Model.Quick_Look.Content.Image_Height := Height;
         Model.Quick_Look.Content.Source_Width := Source_Width;
         Model.Quick_Look.Content.Source_Height := Source_Height;
         Model.Quick_Look.Decoded_Side := Natural'Max (Side, Natural'Max (Width, Height));
         Cut_View (Model);
      end if;
   end Set_Image;

   procedure Set_No_Picture (Model : in out Window_Model; Path : String) is
      Content : Files.Quick_Look.Quick_Look_Content renames Model.Quick_Look.Content;
   begin
      if Model.Quick_Look.Open and then Content.Embedded and then To_String (Content.Image_Path) = Path then
         Support.Touch_Header (Model);
         Content.Embedded := False;
         if Content.Text_Lines.Is_Empty then
            Content.Kind := Files.Quick_Look.Info_Content;
         else
            Content.Kind := Files.Quick_Look.Text_Content;
            Search_Again (Model);
         end if;
      end if;
   end Set_No_Picture;

   function Wants_Line_Count (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open and then Model.Preview_Window
      and then Files.Quick_Look."=" (Model.Quick_Look.Content.Kind, Files.Quick_Look.Text_Content)
      and then Model.Quick_Look.Content.Holds = Files.File_System_Types.No_Text
      and then Model.Quick_Look.Content.Text_Truncated
      and then Model.Quick_Look.Content.Line_Count = 0);

   procedure Set_Line_Count
     (Model  : in out Window_Model;
      Path   : String;
      Count  : Natural;
      Capped : Boolean) is
   begin
      if Wants_Line_Count (Model) and then To_String (Model.Quick_Look.Content.Image_Path) = Path then
         Support.Touch_Header (Model);
         Model.Quick_Look.Content.Line_Count := Count;
         Model.Quick_Look.Content.Lines_Capped := Capped;
      end if;
   end Set_Line_Count;

   procedure Toggle
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      if Model.Quick_Look.Open then
         Reset_Quick_Look (Model);
      elsif Selected_Count (Model) = 1 then
         Claim_Overlay_Input (Model);
         declare
            Item    : constant Files.Items.Directory_Item := Selected_Item (Model);
            Content : constant Files.Quick_Look.Quick_Look_Content :=
              Files.Quick_Look.Prepare_Content
                (Name           => To_String (Item.Name),
                 Filetype       => To_String (Item.Filetype),
                 Icon_Id        => To_String (Item.Icon_Id),
                 Kind           => Item.Kind,
                 Size_Available => Item.Size_Available,
                 Size           => Item.Size,
                 Is_Image       => False,
                 Image_Path     => To_String (Item.Full_Path),
                 Raw_Bytes      => "");
         begin
            Model.Quick_Look :=
              (Open => True, Path => Item.Full_Path, Content => Content, Zoom => Model.Quick_Look.Zoom,
               Full_Size => Model.Quick_Look.Full_Size, Box_Width => Model.Quick_Look.Box_Width,
               Box_Height => Model.Quick_Look.Box_Height, others => <>);
         end;
      end if;
   end Toggle;

   function Is_Open
     (Model : Window_Model)
      return Boolean is
     (Model.Quick_Look.Open);

   function Scroll_Lines
     (Model : Window_Model)
      return Natural is
     (if Model.Quick_Look.Open then Model.Quick_Look.Scroll else 0);

   procedure Set_Text_Metrics
     (Model      : in out Window_Model;
      Max_Scroll : Natural;
      Page_Rows  : Natural) is
   begin
      --  No Touch_Header: a measurement changes nothing drawn.
      Model.Quick_Look.Max_Scroll := Max_Scroll;
      Model.Quick_Look.Page_Rows := Page_Rows;
   end Set_Text_Metrics;

   function Scrolls
     (Model : Window_Model)
      return Boolean is
     (Model.Quick_Look.Open
      and then (Model.Quick_Look.Max_Scroll > 0 or else Has_Cover_And_Text (Model.Quick_Look)
                or else (Shows_Pages (Model)
                         and then (Model.Quick_Look.Content.Page_Count > 1 or else At_Own_Size (Model)))));

   --  Page through a document: its first and last page, and a box's height
   --  of a page drawn larger, else a page.
   procedure Page_Through (Model : in out Window_Model; Move : Page_Move) is
      Look : Quick_Look_State renames Model.Quick_Look;
      Step : constant Natural := Look.View_Height - Look.View_Height / 8;
      Down : constant Boolean := Move = Page_Down;
   begin
      case Move is
         when To_Top =>
            Turn_To (Model, 1);
            Scroll_Full_To (Model, Across => False, Position => 0);
         when To_End =>
            Turn_To (Model, Look.Content.Page_Count);
         when Page_Up | Page_Down =>
            if Shown_Full_Size (Model) and then Look.Full_Page = Look.Content.Page
              and then (if Down then Look.Scroll_Y + Look.View_Height < Look.Full_Height else Look.Scroll_Y > 0)
            then
               Scroll_Full_To
                 (Model, Across => False,
                  Position => (if Down then Look.Scroll_Y + Step else Natural'Max (0, Look.Scroll_Y - Step)));
            else
               Turn_To
                 (Model, Natural'Max (1, Look.Content.Page + (if Down then 1 else -1)), From_End => not Down);
            end if;
      end case;
   end Page_Through;

   procedure Scroll_Page
     (Model : in out Window_Model;
      Move  : Page_Move)
   is
      State  : Quick_Look_State renames Model.Quick_Look;
      Old    : constant Natural := Natural'Min (State.Scroll, State.Max_Scroll);
      Page   : constant Natural := Natural'Max (1, (if State.Page_Rows > 1 then State.Page_Rows - 1 else 1));
      Wanted : constant Natural :=
        (case Move is
            when To_Top    => 0,
            when To_End    => State.Max_Scroll,
            when Page_Up   => (if Old > Page then Old - Page else 0),
            when Page_Down => Natural'Min (State.Max_Scroll, Old + Page));
   begin
      if Shows_Pages (Model) then
         Page_Through (Model, Move);
      elsif Has_Cover_And_Text (State) and then not Shows_Text (State) then
         Show_Book (Model, Text => Move in Page_Down | To_End);
         if Move = To_End then
            --  Cut to its last rows as it is drawn.
            Scroll (Model, Integer'Last);
         end if;
      elsif Old = 0 and then Move in Page_Up | To_Top then
         Show_Book (Model, Text => False);
      elsif State.Open and then Wanted /= State.Scroll then
         Touch_Header (Model);
         State.Scroll := Wanted;
      end if;
   end Scroll_Page;

   procedure Scroll
     (Model : in out Window_Model;
      Lines : Integer)
   is
      --  No more rows than the text can wrap to: one for each line and each
      --  of its bytes.
      function Most_Rows return Natural is
         Total : Long_Long_Integer := 0;
      begin
         for Index in 1 .. Model.Quick_Look.Content.Text_Lines.Length loop
            Total := Total + 1 + Long_Long_Integer (Length (Model.Quick_Look.Content.Text_Lines (Index)));
         end loop;
         return Natural (Long_Long_Integer'Min (Total, Long_Long_Integer (Natural'Last)));
      end Most_Rows;

      Count  : constant Natural := Most_Rows;
      Old    : constant Natural := Model.Quick_Look.Scroll;
      Wanted : constant Natural :=
        (if Lines = Integer'First then 0
         elsif Lines < 0 then (if Old > Natural (-Lines) then Old - Natural (-Lines) else 0)
         elsif Count - Natural'Min (Count, Old) < Natural (Lines) then Count
         else Old + Natural (Lines));
   begin
      if Has_Cover_And_Text (Model.Quick_Look)
        and then (if Shows_Text (Model.Quick_Look) then Old = 0 and then Lines < 0 else Lines in 1 .. Integer'Last - 1)
      then
         --  On from a book's cover, and back to it.
         Show_Book (Model, Text => Lines > 0);
      elsif Model.Quick_Look.Open and then Wanted /= Old then
         Touch_Header (Model);
         Model.Quick_Look.Scroll := Natural'Min (Wanted, Count);
      end if;
   end Scroll;

   function Is_Searchable (Model : Window_Model) return Boolean is
     (Model.Preview_Window and then Model.Quick_Look.Open
      and then (Model.Quick_Look.Content.Document
                or else Files.Quick_Look."=" (Model.Quick_Look.Content.Kind, Files.Quick_Look.Text_Content)));

   procedure Focus_Search (Model : in out Window_Model) is
   begin
      if Model.Preview_Window then
         Show_Book (Model, Text => True);
      end if;
      if Is_Searchable (Model) then
         Touch_Header (Model);
         Model.Quick_Look.Search.Focused := True;
         Model.Focus_Value := Files.UI_Types.Focus_Preview_Search;
      end if;
   end Focus_Search;

   function Search_Is_Active (Model : Window_Model) return Boolean is
     (Is_Searchable (Model)
      and then (Model.Focus_Value = Files.UI_Types.Focus_Preview_Search
                or else Length (Model.Quick_Look.Search.Edit.Text) > 0));

   procedure End_Search (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Quick_Look.Search :=
        (Path => Model.Quick_Look.Path, Pattern => Model.Quick_Look.Search.Pattern, others => <>);
      if Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
      Cut_View (Model);
   end End_Search;

   function Search_Text (Model : Window_Model) return String is (To_String (Model.Quick_Look.Search.Edit.Text));

   procedure Set_Search_Text (Model : in out Window_Model; Text : String) is
   begin
      Touch_Header (Model);
      Model.Quick_Look.Search.Edit := (Text => To_Unbounded_String (Text), Cursor => Text'Length, others => <>);
      Model.Quick_Look.Search.Follow := True;
      Search_Again (Model);
   end Set_Search_Text;

   function Searches_Pattern (Model : Window_Model) return Boolean is (Model.Quick_Look.Search.Pattern);

   procedure Set_Search_Pattern (Model : in out Window_Model; On : Boolean) is
   begin
      if Is_Searchable (Model) and then Model.Quick_Look.Search.Pattern /= On then
         Touch_Header (Model);
         Model.Quick_Look.Search.Pattern := On;
         Model.Quick_Look.Search.Follow := True;
         Search_Again (Model);
      end if;
   end Set_Search_Pattern;

   procedure Step_Search (Model : in out Window_Model; Forward : Boolean) is
      Search : Preview_Search_State renames Model.Quick_Look.Search;
      Count  : constant Natural := Natural (Search.Matches.Length);
   begin
      if Is_Searchable (Model) and then Count > 0 then
         Touch_Header (Model);
         Search.Current :=
           (if Forward then (if Search.Current < Count then Search.Current + 1 else 1)
            else (if Search.Current > 1 then Search.Current - 1 else Count));
         Show_Match (Model);
      end if;
   end Step_Search;

   function Search_Goes_On (Model : Window_Model) return Boolean is
     (Wanted_By_Search (Model) > 0 or else Model.Quick_Look.Search.Cut_Short);

   function Matches (Model : Window_Model) return Guikit.Text_Preview.Match_Vectors.Vector is
     (Model.Quick_Look.Search.Matches);

   function Current_Match (Model : Window_Model) return Natural is (Model.Quick_Look.Search.Current);

   function Match_Is_Unrevealed (Model : Window_Model) return Boolean is
     (Is_Searchable (Model) and then not Model.Quick_Look.Content.Document and then Model.Quick_Look.Search.Reveal);

   procedure Reveal_Match
     (Model      : in out Window_Model;
      Row        : Natural;
      Page_Rows  : Natural;
      Max_Scroll : Natural)
   is
      Look : Quick_Look_State renames Model.Quick_Look;
      Old  : constant Natural := Natural'Min (Look.Scroll, Max_Scroll);
   begin
      Look.Search.Reveal := False;
      if Row > 0 and then (Row <= Old or else Row > Old + Page_Rows) then
         --  A third of the panel above it, so what leads up to it shows.
         Touch_Header (Model);
         Look.Scroll := Natural'Min (Max_Scroll, Natural'Max (0, Row - 1 - Page_Rows / 3));
      end if;
   end Reveal_Match;

   --  The page shown as the one line Guikit.Text_Preview takes it for.
   function Lines_Text (Look : Quick_Look_State; Number : Positive) return String is
     (if Look.Content.Document then To_String (Shown_Page (Look).Text)
      else To_String (Look.Content.Text_Lines (Number)));

   --  The piece of the text a spot is on, by Unit: a place alone for a
   --  character.
   function Piece_At
     (Look : Quick_Look_State;
      Spot : Files.Quick_Look.Text_Spot;
      Unit : Files.Quick_Look.Selection_Unit) return Guikit.Text_Preview.Selection
   is
      Of_Page : constant Boolean := Look.Content.Document;
      Page    : constant Files.Document_Text.Page_Text :=
        (if Of_Page then Shown_Page (Look) else (others => <>));
      At_Line : constant Positive :=
        (if Of_Page then Look.Content.Page
         else Positive'Min (Spot.Place.Line, Natural'Max (1, Look.Content.Text_Lines.Length)));
      Content : constant String := Lines_Text (Look, At_Line);
      Byte    : constant Positive :=
        (if Of_Page then Files.Document_Text.Place_At (Page, Spot.Page_X, Spot.Page_Y)
         else Positive'Min (Spot.Place.Byte, Content'Length + 1));
      Piece   : Guikit.Text_Preview.Selection;
      First   : Positive;
      Last    : Natural;
   begin
      case Unit is
         when Files.Quick_Look.By_Character =>
            Piece := (From => (1, Byte), To => (1, Byte));
         when Files.Quick_Look.By_Word =>
            Piece := Guikit.Text_Preview.Word_At (Content, Byte);
         when Files.Quick_Look.By_Line =>
            if Of_Page then
               Files.Document_Text.Line_At (Page, Byte, First, Last);
               Piece := (From => (1, First), To => (1, Natural'Max (First, Last + 1)));
            else
               Piece := (From => (1, 1), To => (1, Content'Length + 1));
            end if;
      end case;
      Piece.From.Line := At_Line;
      Piece.To.Line := At_Line;
      return Piece;
   end Piece_At;

   --  Show a selection, a document's by marking its page anew.
   procedure Show_Selection (Model : in out Window_Model; Shown : Guikit.Text_Preview.Selection) is
      use type Guikit.Text_Preview.Selection;
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if Shown /= Look.Selection.Shown then
         Touch_Header (Model);
         Look.Selection.Shown := Shown;
         if Look.Content.Document then
            Cut_View (Model);
         end if;
      end if;
   end Show_Selection;

   function Has_Text (Model : Window_Model) return Boolean is
     (Is_Searchable (Model)
      and then (if Model.Quick_Look.Content.Document then Length (Shown_Page (Model.Quick_Look).Text) > 0
                else (for some Index in 1 .. Model.Quick_Look.Content.Text_Lines.Length =>
                        Length (Model.Quick_Look.Content.Text_Lines (Index)) > 0)));

   function Has_Selection (Model : Window_Model) return Boolean is (Selects (Model.Quick_Look));

   procedure Press_Text
     (Model : in out Window_Model;
      Spot  : Files.Quick_Look.Text_Spot;
      Unit  : Files.Quick_Look.Selection_Unit)
   is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if not Is_Searchable (Model) then
         return;
      end if;
      if Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
         Touch_Header (Model);
         Look.Search.Focused := False;
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
      if Has_Text (Model) then
         Look.Selection.Unit := Unit;
         Look.Selection.Held := Piece_At (Look, Spot, Unit);
         Show_Selection (Model, Look.Selection.Held);
      end if;
   end Press_Text;

   procedure Extend_Selection (Model : in out Window_Model; Spot : Files.Quick_Look.Text_Spot) is
      Look  : Quick_Look_State renames Model.Quick_Look;
      Shown : Guikit.Text_Preview.Selection := Look.Selection.Held;
   begin
      if not Has_Text (Model) then
         return;
      elsif Look.Content.Document and then Shown.From.Line /= Look.Content.Page then
         --  Nothing was pressed on this page: from here on.
         Press_Text (Model, Spot, Files.Quick_Look.By_Character);
         return;
      end if;
      declare
         Piece : constant Guikit.Text_Preview.Selection := Piece_At (Look, Spot, Look.Selection.Unit);
      begin
         if Guikit.Text_Preview."<" (Piece.From, Shown.From) then
            Shown.From := Piece.From;
         end if;
         if Guikit.Text_Preview."<" (Shown.To, Piece.To) then
            Shown.To := Piece.To;
         end if;
      end;
      Show_Selection (Model, Shown);
   end Extend_Selection;

   procedure Select_All_Text (Model : in out Window_Model) is
      Look : Quick_Look_State renames Model.Quick_Look;
      Line : Positive;
      All_Of : Guikit.Text_Preview.Selection;
   begin
      if Has_Text (Model) then
         Line := (if Look.Content.Document then Look.Content.Page else Look.Content.Text_Lines.Length);
         All_Of :=
           (From => ((if Look.Content.Document then Line else 1), 1),
            To   => (Line, Lines_Text (Look, Line)'Length + 1));
         Look.Selection.Unit := Files.Quick_Look.By_Character;
         Look.Selection.Held := (From => All_Of.From, To => All_Of.From);
         Show_Selection (Model, All_Of);
      end if;
   end Select_All_Text;

   procedure Clear_Selection (Model : in out Window_Model) is
   begin
      Show_Selection (Model, Guikit.Text_Preview.No_Selection);
      Model.Quick_Look.Selection := (others => <>);
   end Clear_Selection;

   function Selected_Lines (Model : Window_Model) return Guikit.Text_Preview.Selection is
     (if Has_Selection (Model) and then not Model.Quick_Look.Content.Document
      then Model.Quick_Look.Selection.Shown
      else Guikit.Text_Preview.No_Selection);

   function Selected_Text (Model : Window_Model; Line_Break : String) return String is
      Look  : Quick_Look_State renames Model.Quick_Look;
      Shown : Guikit.Text_Preview.Selection renames Look.Selection.Shown;

      function Line (Index : Positive) return String is (Lines_Text (Look, Index));
   begin
      return
        (if not Has_Selection (Model) then ""
         elsif Look.Content.Document
         then Files.Document_Text.Copied (Shown_Page (Look), Shown.From.Byte, Shown.To.Byte - 1, Line_Break)
         else Guikit.Text_Preview.Selected_Text
                (Look.Content.Text_Lines.Length, Line'Access, Shown, Line_Break));
   end Selected_Text;

   function Path
     (Model : Window_Model)
      return String is
     (To_String (Model.Quick_Look.Path));

   function Content_Of
     (Model : Window_Model)
      return Files.Quick_Look.Quick_Look_Content is
     (Model.Quick_Look.Content);

end Files.Model.Quick_Look;

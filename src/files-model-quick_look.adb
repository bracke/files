with Files.Model.Support;

package body Files.Model.Quick_Look is

   use Ada.Strings.Unbounded;
   use Files.Model.Support;
   use type Files.UI_Types.Focus_Target;

   --  The zoom's steps, in percent.
   Zoom_Levels : constant array (Positive range <>) of Positive :=
     [25, 33, 50, 67, 80, 100, 125, 150, 200, 300, 400, 600, 800];

   --  The W x H part of an RGBA image Source_Width wide whose top left
   --  corner is at X0, Y0, read without copying the whole image.
   function Cut
     (Source       : Guikit.Shared_Bytes.Bytes;
      Source_Width : Positive;
      X0, Y0, W, H : Natural)
      return Guikit.Shared_Bytes.Bytes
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
      return Guikit.Shared_Bytes.To_Shared (Part);
   end Cut;

   --  At full size, the part of the image at its own size that the box
   --  holds, from the scroll position kept within the image. False when
   --  there is no such image or box yet.
   function Cut_Full (Model : in out Window_Model) return Boolean is
      use type Files.Quick_Look.Content_Kind;
      Look : Quick_Look_State renames Model.Quick_Look;
      FW   : constant Natural := Look.Full_Width;
      FH   : constant Natural := Look.Full_Height;
   begin
      if not Look.Open or else not Look.Full_Size or else Look.Content.Kind /= Files.Quick_Look.Image_Content
        or else FW = 0 or else FH = 0 or else Look.Box_Width = 0 or else Look.Box_Height = 0
        or else Guikit.Shared_Bytes.Length (Look.Full) /= FW * FH * 4
      then
         return False;
      end if;
      declare
         W : constant Positive := Natural'Min (FW, Look.Box_Width);
         H : constant Positive := Natural'Min (FH, Look.Box_Height);
      begin
         Look.Scroll_X := Natural'Min (Look.Scroll_X, FW - W);
         Look.Scroll_Y := Natural'Min (Look.Scroll_Y, FH - H);
         Look.View := Cut (Look.Full, FW, Look.Scroll_X, Look.Scroll_Y, W, H);
         Look.View_Width := W;
         Look.View_Height := H;
         return True;
      end;
   end Cut_Full;

   --  Cut the part shown out of the image, for its zoom and pan; nothing
   --  to cut at 100 or below, or without a whole image. At full size, the
   --  part of the image at its own size instead (Cut_Full).
   procedure Cut_View (Model : in out Window_Model) is
      use type Files.Quick_Look.Content_Kind;
      Look : Quick_Look_State renames Model.Quick_Look;
      IW   : constant Natural := Look.Content.Image_Width;
      IH   : constant Natural := Look.Content.Image_Height;
   begin
      Look.View := Guikit.Shared_Bytes.To_Shared (Guikit.Shared_Bytes.Byte_Vectors.Empty_Vector);
      Look.View_Width := 0;
      Look.View_Height := 0;
      if Cut_Full (Model) then
         return;
      elsif not Look.Open or else Look.Zoom <= 100 or else Look.Content.Kind /= Files.Quick_Look.Image_Content
        or else IW = 0 or else IH = 0 or else IW > 16_384 or else IH > 16_384
        or else Guikit.Shared_Bytes.Length (Look.Content.Image_Pixels) /= IW * IH * 4
      then
         Look.Pan_X := 0;
         Look.Pan_Y := 0;
         return;
      end if;
      declare
         W      : constant Positive := Natural'Max (1, IW * 100 / Look.Zoom);
         H      : constant Positive := Natural'Max (1, IH * 100 / Look.Zoom);
         Max_X  : constant Natural := IW - W;
         Max_Y  : constant Natural := IH - H;
         X0     : constant Natural := Integer'Max (0, Integer'Min (Max_X, Max_X / 2 + Look.Pan_X));
         Y0     : constant Natural := Integer'Max (0, Integer'Min (Max_Y, Max_Y / 2 + Look.Pan_Y));
      begin
         --  The pan as it was kept within the image.
         Look.Pan_X := X0 - Max_X / 2;
         Look.Pan_Y := Y0 - Max_Y / 2;
         Look.View := Cut (Look.Content.Image_Pixels, IW, X0, Y0, W, H);
         Look.View_Width := W;
         Look.View_Height := H;
      end;
   end Cut_View;

   --  Search the text shown for the field's, from the match shown on
   --  (Search.Place), and have the window scroll to it.
   procedure Search_Again (Model : in out Window_Model) is
      Look   : Quick_Look_State renames Model.Quick_Look;
      Search : Preview_Search_State renames Look.Search;

      function Line (Index : Positive) return String is (To_String (Look.Content.Text_Lines (Index)));
   begin
      Search.Matches.Clear;
      Search.Current := 0;
      Search.Reveal := False;
      if not Is_Searchable (Model) or else Length (Search.Edit.Text) = 0 then
         return;
      end if;
      Search.Matches :=
        Guikit.Text_Preview.Find
          (Natural (Look.Content.Text_Lines.Length), Line'Access, To_String (Search.Edit.Text));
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
         Search.Place := Search.Matches (Search.Current);
         Search.Reveal := True;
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
   begin
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      Model.Quick_Look :=
        (Open => True, Path => Selected_Item (Model).Full_Path, Content => Content, Zoom => Zoom,
         Full_Size => Old.Full_Size, Box_Width => Old.Box_Width, Box_Height => Old.Box_Height,
         Search => Old.Search, others => <>);
      Cut_View (Model);
      --  The search goes on in the next file, from its start; the same file
      --  read again keeps the match shown.
      if Model.Quick_Look.Search.Path /= Model.Quick_Look.Path then
         Model.Quick_Look.Search.Path := Model.Quick_Look.Path;
         Model.Quick_Look.Search.Place := (others => <>);
      end if;
      if Is_Searchable (Model) and then Model.Quick_Look.Search.Focused then
         Model.Focus_Value := Files.UI_Types.Focus_Preview_Search;
      elsif Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
      Search_Again (Model);
   end Open;

   procedure Zoom_By (Model : in out Window_Model; Steps : Integer) is
      Level : Positive := Zoom_Levels'First;
   begin
      if not Model.Quick_Look.Open then
         return;
      end if;
      for Index in Zoom_Levels'Range loop
         if Zoom_Levels (Index) <= Model.Quick_Look.Zoom then
            Level := Index;
         end if;
      end loop;
      declare
         Wanted : constant Positive :=
           (if Steps = Integer'First then 100
            else Zoom_Levels
              (Integer'Max
                 (Zoom_Levels'First,
                  Integer'Min (Zoom_Levels'Last, Level + Integer'Max (-20, Integer'Min (20, Steps))))));
      begin
         --  A zoom step leaves full size: the image is fitted, and zoomed.
         if Model.Quick_Look.Full_Size then
            Model.Quick_Look.Full_Size := False;
            Touch_Header (Model);
            Cut_View (Model);
         end if;
         if Wanted /= Model.Quick_Look.Zoom then
            Touch_Header (Model);
            Model.Quick_Look.Zoom := Wanted;
            Cut_View (Model);
         end if;
      end;
   end Zoom_By;

   function Zoom (Model : Window_Model) return Positive is
     (if Model.Quick_Look.Open then Model.Quick_Look.Zoom else 100);

   function Text_Zoom (Model : Window_Model) return Positive is
      use type Files.Quick_Look.Content_Kind;
   begin
      return
        (if Model.Preview_Window and then Model.Quick_Look.Open
           and then Model.Quick_Look.Content.Kind /= Files.Quick_Look.Image_Content
         then Model.Quick_Look.Zoom
         else 100);
   end Text_Zoom;

   procedure Pan (Model : in out Window_Model; Right : Integer; Down : Integer) is
      Look  : Quick_Look_State renames Model.Quick_Look;
      Old_X : constant Integer := Look.Pan_X;
      Old_Y : constant Integer := Look.Pan_Y;
   begin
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
         return;
      end if;
      if Look.Open and then Look.View_Width > 0 then
         Look.Pan_X := Old_X + Integer'Max (-64, Integer'Min (64, Right)) * Integer'Max (1, Look.View_Width / 8);
         Look.Pan_Y := Old_Y + Integer'Max (-64, Integer'Min (64, Down)) * Integer'Max (1, Look.View_Height / 8);
         Cut_View (Model);
         if Look.Pan_X /= Old_X or else Look.Pan_Y /= Old_Y then
            Touch_Header (Model);
         end if;
      end if;
   end Pan;

   procedure Toggle_Full_Size (Model : in out Window_Model) is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      Touch_Header (Model);
      Look.Full_Size := not Look.Full_Size;
      --  At full size, from the middle; fitted again, at the zoom it had.
      if Look.Full_Size then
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

   function Needs_Full_Image (Model : Window_Model) return Boolean is
     (Full_Size (Model) and then Shows_Image (Model) and then Model.Quick_Look.Full_Width = 0);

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
         Look.Full_Width := Width;
         Look.Full_Height := Height;
         --  Shown from its middle.
         Look.Scroll_X := Natural'Max (0, Width - Look.Box_Width) / 2;
         Look.Scroll_Y := Natural'Max (0, Height - Look.Box_Height) / 2;
         Cut_View (Model);
      end if;
   end Set_Full_Image;

   procedure Set_Box (Model : in out Window_Model; Width : Natural; Height : Natural) is
      Look : Quick_Look_State renames Model.Quick_Look;
   begin
      if Width /= Look.Box_Width or else Height /= Look.Box_Height then
         Look.Box_Width := Width;
         Look.Box_Height := Height;
         if Look.Full_Size and then Look.Full_Width > 0 then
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
     (Full_Size (Model) and then Model.Quick_Look.Full_Width > 0 and then Model.Quick_Look.View_Width > 0);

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
      Touch_Header (Target);
      Close (Source);
   end Detach;

   function Is_Window (Model : Window_Model) return Boolean is (Model.Preview_Window);

   function Left_Origin (Model : Window_Model) return Boolean is
     (Model.Preview_Window and then Model.Current_Path_Value /= Model.Preview_Origin);

   procedure Become_Browser (Model : in out Window_Model) is
   begin
      Model.Preview_Window := False;
      Touch_Header (Model);
   end Become_Browser;

   procedure Set_Image
     (Model  : in out Window_Model;
      Path   : String;
      Pixels : Guikit.Shared_Bytes.Bytes;
      Width  : Natural;
      Height : Natural) is
   begin
      if Model.Quick_Look.Open
        and then To_String (Model.Quick_Look.Content.Image_Path) = Path
      then
         Support.Touch_Header (Model);
         Model.Quick_Look.Content.Image_Pixels := Pixels;
         Model.Quick_Look.Content.Image_Width := Width;
         Model.Quick_Look.Content.Image_Height := Height;
         Cut_View (Model);
      end if;
   end Set_Image;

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
     (Model.Quick_Look.Open and then Model.Quick_Look.Max_Scroll > 0);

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
      if State.Open and then Wanted /= State.Scroll then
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
         for Line of Model.Quick_Look.Content.Text_Lines loop
            Total := Total + 1 + Long_Long_Integer (Length (Line));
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
      if Model.Quick_Look.Open and then Wanted /= Old then
         Touch_Header (Model);
         Model.Quick_Look.Scroll := Natural'Min (Wanted, Count);
      end if;
   end Scroll;

   function Is_Searchable (Model : Window_Model) return Boolean is
     (Model.Preview_Window and then Model.Quick_Look.Open
      and then Files.Quick_Look."=" (Model.Quick_Look.Content.Kind, Files.Quick_Look.Text_Content));

   procedure Focus_Search (Model : in out Window_Model) is
   begin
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
      Model.Quick_Look.Search := (Path => Model.Quick_Look.Path, others => <>);
      if Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
   end End_Search;

   function Search_Text (Model : Window_Model) return String is (To_String (Model.Quick_Look.Search.Edit.Text));

   procedure Set_Search_Text (Model : in out Window_Model; Text : String) is
   begin
      Touch_Header (Model);
      Model.Quick_Look.Search.Edit := (Text => To_Unbounded_String (Text), Cursor => Text'Length);
      Search_Again (Model);
   end Set_Search_Text;

   procedure Step_Search (Model : in out Window_Model; Forward : Boolean) is
      Search : Preview_Search_State renames Model.Quick_Look.Search;
      Count  : constant Natural := Natural (Search.Matches.Length);
   begin
      if Is_Searchable (Model) and then Count > 0 then
         Touch_Header (Model);
         Search.Current :=
           (if Forward then (if Search.Current < Count then Search.Current + 1 else 1)
            else (if Search.Current > 1 then Search.Current - 1 else Count));
         Search.Place := Search.Matches (Search.Current);
         Search.Reveal := True;
      end if;
   end Step_Search;

   function Matches (Model : Window_Model) return Guikit.Text_Preview.Match_Vectors.Vector is
     (Model.Quick_Look.Search.Matches);

   function Current_Match (Model : Window_Model) return Natural is (Model.Quick_Look.Search.Current);

   function Match_Is_Unrevealed (Model : Window_Model) return Boolean is
     (Is_Searchable (Model) and then Model.Quick_Look.Search.Reveal);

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

   function Path
     (Model : Window_Model)
      return String is
     (To_String (Model.Quick_Look.Path));

   function Content_Of
     (Model : Window_Model)
      return Files.Quick_Look.Quick_Look_Content is
     (Model.Quick_Look.Content);

end Files.Model.Quick_Look;

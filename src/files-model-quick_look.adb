with Files.Model.Support;

package body Files.Model.Quick_Look is

   use Ada.Strings.Unbounded;
   use Files.Model.Support;

   --  The zoom's steps, in percent.
   Zoom_Levels : constant array (Positive range <>) of Positive :=
     [25, 33, 50, 67, 80, 100, 125, 150, 200, 300, 400, 600, 800];

   --  Cut the part shown out of the image, for its zoom and pan; nothing
   --  to cut at 100 or below, or without a whole image.
   procedure Cut_View (Model : in out Window_Model) is
      use type Files.Quick_Look.Content_Kind;
      Look : Quick_Look_State renames Model.Quick_Look;
      IW   : constant Natural := Look.Content.Image_Width;
      IH   : constant Natural := Look.Content.Image_Height;
   begin
      Look.View := Guikit.Shared_Bytes.To_Shared (Guikit.Shared_Bytes.Byte_Vectors.Empty_Vector);
      Look.View_Width := 0;
      Look.View_Height := 0;
      if not Look.Open or else Look.Zoom <= 100 or else Look.Content.Kind /= Files.Quick_Look.Image_Content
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
         Source : constant Guikit.Shared_Bytes.Byte_Vectors.Vector :=
           Guikit.Shared_Bytes.To_Vector (Look.Content.Image_Pixels);
         Part   : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      begin
         --  The pan as it was kept within the image.
         Look.Pan_X := X0 - Max_X / 2;
         Look.Pan_Y := Y0 - Max_Y / 2;
         Part.Reserve_Capacity (Ada.Containers.Count_Type (W * H * 4));
         for Row in Y0 .. Y0 + H - 1 loop
            for Offset in (Row * IW + X0) * 4 .. (Row * IW + X0 + W) * 4 - 1 loop
               Part.Append (Source (Source.First_Index + Offset));
            end loop;
         end loop;
         Look.View := Guikit.Shared_Bytes.To_Shared (Part);
         Look.View_Width := W;
         Look.View_Height := H;
      end;
   end Cut_View;

   procedure Open
     (Model   : in out Window_Model;
      Content : Files.Quick_Look.Quick_Look_Content)
   is
      --  The zoom stays while the files are flipped through, and over a
      --  refresh's closing and opening (Reset_Quick_Look keeps it).
      Zoom : constant Positive := Model.Quick_Look.Zoom;
   begin
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      Model.Quick_Look :=
        (Open => True, Path => Selected_Item (Model).Full_Path, Content => Content, Zoom => Zoom, others => <>);
      Cut_View (Model);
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
      if Look.Open and then Look.View_Width > 0 then
         Look.Pan_X := Old_X + Integer'Max (-64, Integer'Min (64, Right)) * Integer'Max (1, Look.View_Width / 8);
         Look.Pan_Y := Old_Y + Integer'Max (-64, Integer'Min (64, Down)) * Integer'Max (1, Look.View_Height / 8);
         Cut_View (Model);
         if Look.Pan_X /= Old_X or else Look.Pan_Y /= Old_Y then
            Touch_Header (Model);
         end if;
      end if;
   end Pan;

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
               others => <>);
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
      Count  : constant Natural := Natural (Model.Quick_Look.Content.Text_Lines.Length);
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

   function Path
     (Model : Window_Model)
      return String is
     (To_String (Model.Quick_Look.Path));

   function Content_Of
     (Model : Window_Model)
      return Files.Quick_Look.Quick_Look_Content is
     (Model.Quick_Look.Content);

end Files.Model.Quick_Look;

with Files.Model.Support;

package body Files.Model.Quick_Look is

   use Ada.Strings.Unbounded;
   use Files.Model.Support;

   procedure Open
     (Model   : in out Window_Model;
      Content : Files.Quick_Look.Quick_Look_Content) is
   begin
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      Model.Quick_Look :=
        (Open => True, Path => Selected_Item (Model).Full_Path, Content => Content, others => <>);
   end Open;

   procedure Close
     (Model : in out Window_Model)
     renames Files.Model.Support.Close_Quick_Look;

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
            Model.Quick_Look := (Open => True, Path => Item.Full_Path, Content => Content, others => <>);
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

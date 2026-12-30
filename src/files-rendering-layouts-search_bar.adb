with Ada.Strings.Unbounded;

with Files.Localization;

with Guikit.Dropdown;
with Guikit.Layout;

package body Files.Rendering.Layouts.Search_Bar is

   use type Files.Search_Bar.Control;
   use Guikit.Layout;

   --  The options of a menu as they are shown.
   function Labels_Of (Which : Files.Search_Bar.Menu) return Guikit.Dropdown.Label_Vectors.Vector is
   begin
      return Result : Guikit.Dropdown.Label_Vectors.Vector do
         for Option in 1 .. Files.Search_Bar.Option_Count (Which) loop
            Result.Append
              (Ada.Strings.Unbounded.To_Unbounded_String
                 (Files.Localization.Text (Files.Search_Bar.Option_Key (Which, Option))));
         end loop;
      end return;
   end Labels_Of;

   --  The controls' places with the bar at Top, and how many rows it takes.
   procedure Place
     (Top         : Natural;
      Width       : Natural;
      Line_Height : Positive;
      Places      : out Control_Places;
      Rows        : out Positive)
   is
      Margin : constant Natural := Toolbar_Field_Margin (Line_Height);
      Cell_W : constant Natural := Caret_Advance_Width (Line_Height);
      Row_H  : constant Natural := Toolbar_Height (Line_Height);
      Last_X : constant Natural := (if Width > Margin then Width - Margin else 0);
      Next_X : Natural := Margin;
      Row_Y  : Natural := Top;

      --  A control's label, before its box, the box, and the two together.
      type Extent is record
         Label_W : Natural := 0;
         Before  : Natural := 0;
         Box_W   : Natural := 0;
         Whole   : Natural := 0;
      end record;

      function Extent_Of (Which : Files.Search_Bar.Control) return Extent is
         Is_Menu : constant Boolean := Which in Files.Search_Bar.Menu;
         Is_Icon : constant Boolean := Which in Files.Search_Bar.Save_Button | Files.Search_Bar.Reset_Button;
         Label   : constant String :=
           (if Which = Files.Search_Bar.Pattern_Switch then Files.Search_Bar.Pattern_Label
            elsif Which = Files.Search_Bar.Pattern_Helper then Files.Search_Bar.Helper_Label
            else Files.Localization.Text (Files.Search_Bar.Label_Key (Which)));
         Label_W : constant Natural := (if Is_Menu then Label_Pixel_Width (Label, Cell_W) else 0);
         Before  : constant Natural := (if Is_Menu then Saturating_Add (Label_W, Margin) else 0);
         Box_W   : constant Natural :=
           (if Is_Menu then Guikit.Dropdown.Natural_Width (Labels_Of (Which), Line_Height)
            elsif Is_Icon then Scaled (Toolbar_Button_Width, Line_Height)
            else Button_Width (Label, Line_Height));
      begin
         return (Label_W, Before, Box_W, Saturating_Add (Before, Box_W));
      end Extent_Of;

      Extents : constant array (Files.Search_Bar.Control) of Extent :=
        [for Which in Files.Search_Bar.Control => Extent_Of (Which)];

      --  The controls stand closer where that keeps them all in one row.
      function Gap_Between return Natural is
         Wide  : constant Natural := Saturating_Multiply (Margin, 2);
         Total : Natural := Margin;
      begin
         for Item of Extents loop
            Total := Saturating_Add (Total, Item.Whole);
         end loop;
         return
           (if Saturating_Add (Total, Saturating_Multiply (Wide, Extents'Length - 1)) > Last_X
              and then Saturating_Add (Total, Saturating_Multiply (Margin, Extents'Length - 1)) <= Last_X
            then Margin else Wide);
      end Gap_Between;

      Gap : constant Natural := Gap_Between;
   begin
      Rows := 1;
      Places := [others => <>];
      for Which in Files.Search_Bar.Control loop
         declare
            Size  : Extent renames Extents (Which);
            Box_H : constant Natural :=
              (if Which in Files.Search_Bar.Pattern_Switch | Files.Search_Bar.Pattern_Helper
               then Button_Height (Line_Height)
               else Toolbar_Input_Height (Line_Height));
            --  Saving the search and taking everything back are apart from
            --  the choices, at the right edge as the toolbar's last button
            --  is, the first with room for the other beside it.
            Kept  : constant Natural :=
              (case Which is
                  when Files.Search_Bar.Save_Button  =>
                    Saturating_Add (Size.Whole, Extents (Files.Search_Bar.Reset_Button).Whole),
                  when Files.Search_Bar.Reset_Button => Size.Whole,
                  when others                        => 0);
            End_X : constant Natural := (if Kept > 0 then Width else Last_X);
         begin
            --  The two go to another row together.
            if Next_X > Margin
              and then Saturating_Add (Next_X, Natural'Max (Kept, Size.Whole)) > End_X
            then
               Rows := Rows + 1;
               Row_Y := Saturating_Add (Row_Y, Row_H);
               Next_X := Margin;
            end if;
            if Kept > 0 and then Saturating_Add (Next_X, Kept) <= End_X then
               Next_X := End_X - Kept;
            end if;
            Places (Which) :=
              (Label_X     => Next_X,
               Label_Width => Size.Label_W,
               X           => Saturating_Add (Next_X, Size.Before),
               Y           => Saturating_Add (Row_Y, (if Row_H > Box_H then (Row_H - Box_H) / 2 else 0)),
               Width       =>
                 Natural'Min (Size.Box_W, (if Width > Next_X + Size.Before then Width - Next_X - Size.Before else 0)),
               Height      => Box_H);
            Next_X :=
              Saturating_Add
                (Next_X, Saturating_Add (Size.Whole, (case Which is
                                           when Files.Search_Bar.Save_Button    => 0,
                                           when Files.Search_Bar.Pattern_Switch => Margin,
                                           when others                          => Gap)));
         end;
      end loop;
   end Place;

   function Is_Shown (Snapshot : View_Snapshot) return Boolean is
     (Snapshot.Search_Bar_Open and then not Snapshot.Settings_Window and then not Snapshot.Preview_Window);

   function Top_Of (Snapshot : View_Snapshot; Line_Height : Positive) return Natural is
     (Saturating_Add (Toolbar_Y (Snapshot, Line_Height), Toolbar_Height (Line_Height)));

   function Shown_Places
     (Snapshot : View_Snapshot; Width : Natural; Line_Height : Positive) return Control_Places is
     (if Is_Shown (Snapshot) then Places_Of (Top_Of (Snapshot, Line_Height), Width, Line_Height)
      else [others => <>]);

   function Height_Of (Snapshot : View_Snapshot; Width : Natural; Line_Height : Positive) return Natural is
     (if Is_Shown (Snapshot) then Height_Of (Width, Line_Height) else 0);

   function Places_Of (Top : Natural; Width : Natural; Line_Height : Positive) return Control_Places is
      Rows : Positive;
   begin
      return Places : Control_Places do
         Place (Top, Width, Line_Height, Places, Rows);
      end return;
   end Places_Of;

   function Height_Of (Width : Natural; Line_Height : Positive) return Natural is
      Places : Control_Places;
      Rows   : Positive;
   begin
      Place (0, Width, Line_Height, Places, Rows);
      return Saturating_Multiply (Toolbar_Height (Line_Height), Rows);
   end Height_Of;

   function Control_At
     (Places : Control_Places;
      X      : Natural;
      Y      : Natural;
      Which  : out Files.Search_Bar.Control)
      return Boolean is
   begin
      Which := Files.Search_Bar.Control'First;
      for Candidate in Places'Range loop
         declare
            Item : Control_Place renames Places (Candidate);
         begin
            if X >= Item.X and then X - Item.X < Item.Width and then Y >= Item.Y and then Y - Item.Y < Item.Height then
               Which := Candidate;
               return True;
            end if;
         end;
      end loop;
      return False;
   end Control_At;

   function Menu_Place_Of
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Menu_Place
   is
      Row_H : constant Natural := Bottom_Bar_Height (Line_Height);
      Pad   : constant Natural := Scaled (Sort_Menu_Padding, Line_Height);
   begin
      if not Snapshot.Search_Menu_Open or else not Is_Shown (Snapshot) then
         return (others => <>);
      end if;
      declare
         Box   : constant Control_Place :=
           Shown_Places (Snapshot, Layout.Width, Line_Height) (Snapshot.Search_Menu);
         Rows  : constant Positive := Files.Search_Bar.Option_Count (Snapshot.Search_Menu);
         Width : constant Natural := Natural'Min (Box.Width, Layout.Width);
         Y     : constant Natural := Saturating_Add (Box.Y, Box.Height);
      begin
         return
           (X          => Natural'Min (Box.X, Layout.Width - Width),
            Y          => Y,
            Width      => Width,
            Height     => Saturating_Add (Saturating_Multiply (Row_H, Rows), Saturating_Multiply (Pad, 2)),
            Rows_Y     => Saturating_Add (Y, Pad),
            Row_Height => Row_H,
            Row_Count  => Rows);
      end;
   end Menu_Place_Of;

   function Option_At (Menu : Menu_Place; X : Natural; Y : Natural) return Natural is
     (if Menu.Row_Height > 0 and then X >= Menu.X and then X - Menu.X < Menu.Width
        and then Y >= Menu.Rows_Y and then (Y - Menu.Rows_Y) / Menu.Row_Height < Menu.Row_Count
      then (Y - Menu.Rows_Y) / Menu.Row_Height + 1
      else 0);

end Files.Rendering.Layouts.Search_Bar;

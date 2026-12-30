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
      Gap    : constant Natural := Saturating_Multiply (Margin, 2);
      Cell_W : constant Natural := Caret_Advance_Width (Line_Height);
      Row_H  : constant Natural := Toolbar_Height (Line_Height);
      Last_X : constant Natural := (if Width > Margin then Width - Margin else 0);
      Next_X : Natural := Margin;
      Row_Y  : Natural := Top;
   begin
      Rows := 1;
      Places := [others => <>];
      for Which in Files.Search_Bar.Control loop
         declare
            Is_Menu : constant Boolean := Which in Files.Search_Bar.Menu;
            Label   : constant String :=
              (if Which = Files.Search_Bar.Pattern_Switch then Files.Search_Bar.Pattern_Label
               else Files.Localization.Text (Files.Search_Bar.Label_Key (Which)));
            Label_W : constant Natural := (if Is_Menu then Label_Pixel_Width (Label, Cell_W) else 0);
            Before  : constant Natural := (if Is_Menu then Saturating_Add (Label_W, Margin) else 0);
            Box_W   : constant Natural :=
              (if Is_Menu then Guikit.Dropdown.Natural_Width (Labels_Of (Which), Line_Height)
               else Button_Width (Label, Line_Height));
            Whole   : constant Natural := Saturating_Add (Before, Box_W);
            Box_H   : constant Natural :=
              (if Is_Menu then Toolbar_Input_Height (Line_Height) else Button_Height (Line_Height));
            Item    : Control_Place renames Places (Which);
         begin
            if Next_X > Margin and then Saturating_Add (Next_X, Whole) > Last_X then
               Rows := Rows + 1;
               Row_Y := Saturating_Add (Row_Y, Row_H);
               Next_X := Margin;
            end if;
            --  Taking everything back is apart from the choices, at the right.
            if Which = Files.Search_Bar.Reset_Button and then Saturating_Add (Next_X, Whole) <= Last_X then
               Next_X := Last_X - Whole;
            end if;
            Item :=
              (Label_X     => Next_X,
               Label_Width => Label_W,
               X           => Saturating_Add (Next_X, Before),
               Y           => Saturating_Add (Row_Y, (if Row_H > Box_H then (Row_H - Box_H) / 2 else 0)),
               Width       => Natural'Min (Box_W, (if Width > Next_X + Before then Width - Next_X - Before else 0)),
               Height      => Box_H);
            Next_X := Saturating_Add (Next_X, Saturating_Add (Whole, Gap));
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

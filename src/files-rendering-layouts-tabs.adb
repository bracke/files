with Guikit.Layout;

package body Files.Rendering.Layouts.Tabs is

   --  A tab's widest and narrowest, in text lines.
   Widest_Lines    : constant := 14;
   Narrowest_Lines : constant := 6;

   function Strip_Of
     (Width : Natural; Line_Height : Positive; Count : Natural; First : Positive) return Tab_Strip
   is
      Button    : constant Natural := Natural'Min (Width, Tab_Bar_Height (Line_Height));
      Widest    : constant Natural := Guikit.Layout.Saturating_Multiply (Line_Height, Widest_Lines);
      Narrowest : constant Positive :=
        Positive'Max (1, Guikit.Layout.Saturating_Multiply (Line_Height, Narrowest_Lines));
      Room      : constant Natural := Width - Button;
   begin
      return Strip : Tab_Strip := (Count => Count, Line => Line_Height, Button_W => Button, others => <>) do
         if Count = 0 then
            return;
         end if;
         Strip.Scrolls := Count > 1 and then Room / Count < Narrowest;
         if Strip.Scrolls then
            declare
               Between : constant Natural := (if Room > 2 * Button then Room - 2 * Button else 0);
            begin
               Strip.Shown := Natural'Min (Count, Natural'Max (1, Between / Narrowest));
               Strip.Each := Natural'Min (Widest, Between / Strip.Shown);
               Strip.Left := Button;
            end;
         else
            Strip.Shown := Count;
            Strip.Each := Natural'Min (Widest, Room / Count);
         end if;
         Strip.First := Positive'Min (First, Count - Strip.Shown + 1);
         Strip.Later_X := Strip.Left + Strip.Shown * Strip.Each;
         Strip.New_X := (if Strip.Scrolls then Strip.Later_X + Button else Strip.Later_X);
      end return;
   end Strip_Of;

   function Strip_Of (Snapshot : View_Snapshot; Layout : Layout_Metrics) return Tab_Strip is
     (Strip_Of (Layout.Width, Layout.Line_Height, Natural (Snapshot.Tab_Names.Length), Snapshot.First_Tab));

   function First_Showing (Strip : Tab_Strip; Tab : Positive) return Positive is
     (if Tab < Strip.First then Tab
      elsif Strip.Shown > 0 and then Tab >= Strip.First + Strip.Shown then Tab - Strip.Shown + 1
      else Strip.First);

   function Place_Of (Strip : Tab_Strip; Index : Positive) return Tab_Place is
      Close : constant Natural := Natural'Min (Strip.Line, Strip.Each / 3);
      --  As far from the line that ends the tab, a pixel wide, as from the
      --  tab's top (Tab_Bar_Height).
      Inset : constant Natural := Strip.Line / 4 + 1;
   begin
      if Index not in Strip.First .. Strip.First + Strip.Shown - 1 then
         return (others => <>);
      end if;
      return Place : Tab_Place :=
        (X           => Strip.Left + Strip.Each * (Index - Strip.First),
         Width       => Strip.Each,
         Close_X     => 0,
         Close_Width => Close)
      do
         Place.Close_X :=
           (if Strip.Each > Close + Inset then Place.X + Strip.Each - Close - Inset else Place.X);
      end return;
   end Place_Of;

   function Hit_At (Layout : Layout_Metrics; Strip : Tab_Strip; X, Y : Natural) return Tab_Hit is
   begin
      if Strip.Count = 0 or else not Guikit.Layout.Within (Y, Tab_Bar_Y, Tab_Bar_Rows_Height (Layout)) then
         return (others => <>);
      elsif Guikit.Layout.Within (X, Strip.New_X, Strip.Button_W) then
         return (Part => New_Button, Tab => 0);
      elsif Strip.Scrolls and then Guikit.Layout.Within (X, 0, Strip.Button_W) then
         return (Part => Earlier_Button, Tab => 0);
      elsif Strip.Scrolls and then Guikit.Layout.Within (X, Strip.Later_X, Strip.Button_W) then
         return (Part => Later_Button, Tab => 0);
      elsif Strip.Each > 0 and then Guikit.Layout.Within (X, Strip.Left, Strip.Shown * Strip.Each) then
         declare
            Tab   : constant Positive := Strip.First + (X - Strip.Left) / Strip.Each;
            Place : constant Tab_Place := Place_Of (Strip, Tab);
         begin
            return
              (Part =>
                 (if Guikit.Layout.Within (X, Place.Close_X, Place.Close_Width) then Tab_Part_Close
                  else Tab_Part_Name),
               Tab  => Tab);
         end;
      end if;
      return (others => <>);
   end Hit_At;

end Files.Rendering.Layouts.Tabs;

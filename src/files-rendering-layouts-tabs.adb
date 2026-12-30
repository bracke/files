with Ada.Strings.Unbounded;
with Guikit.Layout;

package body Files.Rendering.Layouts.Tabs is

   --  A tab's width unless its name takes more, and its narrowest, in text
   --  lines.
   Usual_Lines     : constant := 7;
   Narrowest_Lines : constant := 6;

   --  The room at either side of a tab's name, and beside its close button:
   --  as far from the line that ends the tab, a pixel wide, as from the
   --  tab's top (Tab_Bar_Height).
   function Name_Inset (Line_Height : Positive) return Natural is (Line_Height / 2);
   function Close_Inset (Line_Height : Positive) return Natural is (Line_Height / 4 + 1);

   --  How wide a tab is where there is room (Place_Of gives its name what
   --  the insets and the close button, a line wide, leave).
   function Wanted_Width (Name : String; Line_Height : Positive) return Natural is
     (Natural'Max
        (Guikit.Layout.Saturating_Multiply (Line_Height, Usual_Lines),
         Guikit.Layout.Saturating_Add
           (Guikit.Layout.Label_Pixel_Width (Name, Guikit.Layout.Caret_Advance_Width (Line_Height)),
            2 * Name_Inset (Line_Height) + Line_Height + Close_Inset (Line_Height))));

   function Strip_Of
     (Width : Natural; Line_Height : Positive; Names : Files.Types.String_Vectors.Vector; First : Positive)
      return Tab_Strip
   is
      Count     : constant Natural := Natural (Names.Length);
      Button    : constant Natural := Natural'Min (Width, Tab_Bar_Height (Line_Height));
      Narrowest : constant Positive :=
        Positive'Max (1, Guikit.Layout.Saturating_Multiply (Line_Height, Narrowest_Lines));
      Room      : constant Natural := Width - Button;
      Wanted    : Edge_Vectors.Vector;

      --  How wide the tabs are together, none wider than Most.
      function Total (Most : Natural) return Natural is
      begin
         return Sum : Natural := 0 do
            for Each of Wanted loop
               Sum := Guikit.Layout.Saturating_Add (Sum, Natural'Min (Each, Most));
            end loop;
         end return;
      end Total;

      --  The most a tab may take for all to fit the bar.
      function Widest_Fitting return Natural is
         Low  : Natural := 0;
         High : Natural := Room;
         Mid  : Natural;
      begin
         while Low < High loop
            Mid := High - (High - Low) / 2;
            if Total (Mid) <= Room then
               Low := Mid;
            else
               High := Mid - 1;
            end if;
         end loop;
         return Low;
      end Widest_Fitting;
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
               Strip.Left := Button;
               Strip.First := Positive'Min (First, Count - Strip.Shown + 1);
               for Tab in 0 .. Strip.Shown loop
                  Strip.Edges.Append (Strip.Left + Tab * (Between / Strip.Shown));
               end loop;
            end;
         else
            Strip.Shown := Count;
            for Name of Names loop
               Wanted.Append (Wanted_Width (Ada.Strings.Unbounded.To_String (Name), Line_Height));
            end loop;
            declare
               Most : constant Natural := Widest_Fitting;
            begin
               Strip.Edges.Append (Strip.Left);
               for Each of Wanted loop
                  Strip.Edges.Append (Strip.Edges.Last_Element + Natural'Min (Each, Most));
               end loop;
            end;
         end if;
         Strip.Later_X := Strip.Edges.Last_Element;
         Strip.New_X := (if Strip.Scrolls then Strip.Later_X + Button else Strip.Later_X);
      end return;
   end Strip_Of;

   function Strip_Of (Snapshot : View_Snapshot; Layout : Layout_Metrics) return Tab_Strip is
     (Strip_Of (Layout.Width, Layout.Line_Height, Snapshot.Tab_Names, Snapshot.First_Tab));

   function First_Showing (Strip : Tab_Strip; Tab : Positive) return Positive is
     (if Tab < Strip.First then Tab
      elsif Strip.Shown > 0 and then Tab >= Strip.First + Strip.Shown then Tab - Strip.Shown + 1
      else Strip.First);

   function Place_Of (Strip : Tab_Strip; Index : Positive) return Tab_Place is
   begin
      if Index not in Strip.First .. Strip.First + Strip.Shown - 1 then
         return (others => <>);
      end if;
      declare
         Slot  : constant Positive := Index - Strip.First + 1;
         X     : constant Natural := Strip.Edges (Slot);
         Width : constant Natural := Strip.Edges (Slot + 1) - X;
         Close : constant Natural := Natural'Min (Strip.Line, Width / 3);
         Inset : constant Natural := Close_Inset (Strip.Line);
         Ahead : constant Natural := Name_Inset (Strip.Line);
         --  The close button from the tab's left edge, and so the name's end.
         Reach : constant Natural := (if Width > Close + Inset then Width - Close - Inset else 0);
      begin
         return
           (X           => X,
            Width       => Width,
            Name_X      => X + Ahead,
            Name_Width  => (if Reach > 2 * Ahead then Reach - 2 * Ahead else 0),
            Close_X     => X + Reach,
            Close_Width => Close);
      end;
   end Place_Of;

   function Hit_At (Layout : Layout_Metrics; Strip : Tab_Strip; X, Y : Natural) return Tab_Hit is
   begin
      if Strip.Count = 0 or else not Guikit.Layout.Within (Y, Tab_Bar_Y, Tab_Bar_Height (Layout.Line_Height)) then
         return (others => <>);
      elsif Guikit.Layout.Within (X, Strip.New_X, Strip.Button_W) then
         return (Part => New_Button, Tab => 0);
      elsif Strip.Scrolls and then Guikit.Layout.Within (X, 0, Strip.Button_W) then
         return (Part => Earlier_Button, Tab => 0);
      elsif Strip.Scrolls and then Guikit.Layout.Within (X, Strip.Later_X, Strip.Button_W) then
         return (Part => Later_Button, Tab => 0);
      end if;
      for Tab in Strip.First .. Strip.First + Strip.Shown - 1 loop
         declare
            Place : constant Tab_Place := Place_Of (Strip, Tab);
         begin
            if Guikit.Layout.Within (X, Place.X, Place.Width) then
               return
                 (Part =>
                    (if Guikit.Layout.Within (X, Place.Close_X, Place.Close_Width) then Tab_Part_Close
                     else Tab_Part_Name),
                  Tab  => Tab);
            end if;
         end;
      end loop;
      return (others => <>);
   end Hit_At;

end Files.Rendering.Layouts.Tabs;

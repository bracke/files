--  What lies inside the tab bar: the tabs side by side, each with its close
--  button, the New Tab button after them and, when the tabs do not all fit
--  at a readable width, a button at either end that scrolls them. Drawing
--  and every hit test place them here. The bar's own region
--  (Tab_Bar_Rows_Height) stays with the parent.
package Files.Rendering.Layouts.Tabs is

   --  Where tabs side by side begin, the last one's end after them.
   package Edge_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Natural);

   --  Which tabs a bar shows and where it puts them and its buttons.
   type Tab_Strip is record
      --  How many tabs the window has; the first one shown and how many
      --  are shown, all of them unless the bar scrolls.
      Count     : Natural := 0;
      First     : Positive := 1;
      Shown     : Natural := 0;
      --  The first shown tab's left edge; each shown one's, and the last
      --  one's right edge after them.
      Left      : Natural := 0;
      Edges     : Edge_Vectors.Vector;
      Line      : Positive := 1;
      --  The buttons' width. The scroll buttons, Earlier at the left edge
      --  and Later after the last shown tab, are there while Scrolls.
      Button_W  : Natural := 0;
      Scrolls   : Boolean := False;
      Later_X   : Natural := 0;
      New_X     : Natural := 0;
   end record;

   --  Lay out the bar: each tab is seven lines wide, or as wide as its name
   --  takes. When the bar is too narrow for that, the widest are cut down
   --  until all fit; when that would leave less than six lines each, only
   --  those that fit are shown, from First on, and share the bar alike.
   --
   --  @param Width The window's (or pane's) width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Names The names of the window's tabs, in order.
   --  @param First The first tab to show, held to those that fill the bar.
   --  @return The strip.
   function Strip_Of
     (Width : Natural; Line_Height : Positive; Names : Files.Types.String_Vectors.Vector; First : Positive)
      return Tab_Strip;

   --  @param Snapshot The view shown.
   --  @param Layout High-level window layout metrics.
   --  @return Its tab bar's strip.
   function Strip_Of (Snapshot : View_Snapshot; Layout : Layout_Metrics) return Tab_Strip;

   --  The first tab to show so that Tab is among those shown, moving the
   --  strip no further than that takes.
   --
   --  @param Strip The strip as it is.
   --  @param Tab The tab to bring into view.
   --  @return The first tab to show.
   function First_Showing (Strip : Tab_Strip; Tab : Positive) return Positive;

   --  Where one tab sits in the bar: its left edge and width, its name's and
   --  its close button's.
   type Tab_Place is record
      X           : Natural := 0;
      Width       : Natural := 0;
      Name_X      : Natural := 0;
      Name_Width  : Natural := 0;
      Close_X     : Natural := 0;
      Close_Width : Natural := 0;
   end record;

   --  @param Strip The bar's strip.
   --  @param Index Which tab, counted from 1.
   --  @return Its place; no width when it is scrolled out of the bar.
   function Place_Of (Strip : Tab_Strip; Index : Positive) return Tab_Place;

   --  What of the bar a point is on.
   type Tab_Part is (No_Part, Tab_Part_Name, Tab_Part_Close, New_Button, Earlier_Button, Later_Button);

   type Tab_Hit is record
      Part : Tab_Part := No_Part;
      --  The tab, counted from 1, for its name or close button; else 0.
      Tab  : Natural := 0;
   end record;

   --  @param Layout High-level window layout metrics.
   --  @param Strip The bar's strip.
   --  @param X Point in window pixels.
   --  @param Y Point in window pixels.
   --  @return What the point is on.
   function Hit_At (Layout : Layout_Metrics; Strip : Tab_Strip; X, Y : Natural) return Tab_Hit;

end Files.Rendering.Layouts.Tabs;

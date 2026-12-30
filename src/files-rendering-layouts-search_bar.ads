with Files.Search_Bar;

--  The search bar under the toolbar: where its controls and its open menu
--  lie, and which of them a point hits -- what their drawing and their hit
--  tests both resolve against.
package Files.Rendering.Layouts.Search_Bar is

   --  Where a control is.
   --
   --  @field Label_X Left edge of the label before a menu's box.
   --  @field Label_Width Its width, 0 for a button, which has its label in it.
   --  @field X Left edge of the box or button.
   --  @field Y Its top.
   --  @field Width Its width.
   --  @field Height Its height.
   type Control_Place is record
      Label_X     : Natural := 0;
      Label_Width : Natural := 0;
      X           : Natural := 0;
      Y           : Natural := 0;
      Width       : Natural := 0;
      Height      : Natural := 0;
   end record;

   --  Every control's place.
   type Control_Places is array (Files.Search_Bar.Control) of Control_Place;

   --  Place the bar's controls from left to right, going on in a further
   --  row where the window is too narrow for one.
   --
   --  @param Snapshot View snapshot.
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The places, each 0 wide while the bar is not shown.
   function Shown_Places
     (Snapshot : View_Snapshot; Width : Natural; Line_Height : Positive) return Control_Places;

   --  @param Snapshot View snapshot.
   --  @param Line_Height Text line height in pixels.
   --  @return The bar's top: the toolbar's foot.
   function Top_Of (Snapshot : View_Snapshot; Line_Height : Positive) return Natural;

   --  @param Snapshot View snapshot.
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The bar's height: a toolbar's for each row it needs, 0 while
   --    it is not shown.
   function Height_Of (Snapshot : View_Snapshot; Width : Natural; Line_Height : Positive) return Natural;

   --  @param Places The controls' places.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @param Which The control the point is on.
   --  @return False when it is on none.
   function Control_At
     (Places : Control_Places;
      X      : Natural;
      Y      : Natural;
      Which  : out Files.Search_Bar.Control)
      return Boolean;

   --  Where the open menu is.
   --
   --  @field X Left edge.
   --  @field Y Top.
   --  @field Width Width, 0 while no menu is open.
   --  @field Height Height.
   --  @field Rows_Y Top of the first option.
   --  @field Row_Height Height of an option.
   --  @field Row_Count How many options there are.
   type Menu_Place is record
      X          : Natural := 0;
      Y          : Natural := 0;
      Width      : Natural := 0;
      Height     : Natural := 0;
      Rows_Y     : Natural := 0;
      Row_Height : Natural := 0;
      Row_Count  : Natural := 0;
   end record;

   --  Place the open menu under its box, inside the window's width.
   --
   --  @param Snapshot View snapshot.
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Its place.
   function Menu_Place_Of
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Menu_Place;

   --  @param Menu The menu's place.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @return The option the point is on, 0 for none.
   function Option_At (Menu : Menu_Place; X : Natural; Y : Natural) return Natural;

private

   --  @param Snapshot View snapshot.
   --  @return Whether the window shows the bar.
   function Is_Shown (Snapshot : View_Snapshot) return Boolean;

   --  Shown_Places of a bar at Top, shown or not.
   --
   --  @param Top The bar's top in pixels.
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The places.
   function Places_Of (Top : Natural; Width : Natural; Line_Height : Positive) return Control_Places;

   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The height of a bar that is shown.
   function Height_Of (Width : Natural; Line_Height : Positive) return Natural;

end Files.Rendering.Layouts.Search_Bar;

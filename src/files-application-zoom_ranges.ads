with Files.Preference_Types;
with Files.Rendering;
with Guikit.Draw;

--  The bottom bar's zoom slider as a screen reader reads and sets it: a
--  value between a least and a most, changed by a step
--  (A11y.Range_Controls). A frame's node says where the slider is, this
--  says what it stands at, and brings back what was asked for.
package Files.Application.Zoom_Ranges is

   --  What a screen reader is told beside a frame's nodes: the value of each
   --  zoom slider among them. Split, only the active pane's can be set.
   --
   --  @param Nodes The nodes shown, the active pane's before the other's.
   --  @param Own_Nodes How many of them are the active pane's; all of them
   --    when the window is not split.
   --  @param Window The window's key.
   --  @param View The active pane's view mode, whose zoom the slider sets.
   --  @param Active The active pane's slider.
   --  @param Other The other pane's.
   --  @return One detail for each node up to the last slider; none without one.
   function Details_Of
     (Nodes     : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Own_Nodes : Natural;
      Window    : Files.Application.Window_Key;
      View      : Files.Preference_Types.View_Mode;
      Active    : Files.Rendering.Shown_Slider;
      Other     : Files.Rendering.Shown_Slider := (others => <>))
      return Guikit.Draw.Accessibility_Detail_Vectors.Vector;

   --  A zoom a screen reader asked for.
   type Zoom_Request is record
      Window  : Files.Application.Window_Key := 0;
      --  The view mode the slider was read in.
      View    : Files.Preference_Types.View_Mode := Files.Preference_Types.View_Mode'First;
      Percent : Positive := 100;
   end record;

   --  @param Item The oldest zoom asked for and not yet taken.
   --  @return False when there is none.
   function Next (Item : out Zoom_Request) return Boolean;

end Files.Application.Zoom_Ranges;

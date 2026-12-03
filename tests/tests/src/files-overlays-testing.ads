--  Test-only queries of Files.Overlays, kept out of the program.
package Files.Overlays.Testing is

   --  How many times Fields was built.
   --
   --  @param Fields A fields cache.
   --  @return Builds so far.
   function Builds (Fields : Settings_Fields_Cache) return Natural;

   --  Draw the settings panel within a region, its fields rebuilt
   --  (Files.Overlays.Build_Settings_Frame, with no fields cache).
   --
   --  @param Model Model whose panel to draw.
   --  @param Region Where the overlay is drawn.
   --  @param Focused Whether the panel has keyboard focus.
   --  @param Hover_X Cursor X in pixels, or negative when off-window.
   --  @param Hover_Y Cursor Y in pixels.
   --  @param Rectangles Out: rectangle commands.
   --  @param Text Out: text commands.
   --  @param Accessibility Out: accessibility nodes.
   procedure Build_Settings_Frame
     (Model         : in out Files.Model.Window_Model;
      Region        : Overlay_Region;
      Focused       : Boolean;
      Hover_X       : Integer := -1;
      Hover_Y       : Integer := -1;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector);
end Files.Overlays.Testing;

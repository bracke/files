package body Files.Overlays.Testing is

   function Builds (Fields : Settings_Fields_Cache) return Natural is (Fields.Build_Count);

   procedure Build_Settings_Frame
     (Model         : in out Files.Model.Window_Model;
      Region        : Overlay_Region;
      Focused       : Boolean;
      Hover_X       : Integer := -1;
      Hover_Y       : Integer := -1;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector)
     renames Files.Overlays.Build_Settings_Frame;
end Files.Overlays.Testing;

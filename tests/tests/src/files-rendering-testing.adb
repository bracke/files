with Ada.Strings.Unbounded;
with Files.Rendering.Geometry;
with Files.Rendering.Labels;
with Files.Rendering.Labels.Testing;

package body Files.Rendering.Testing is

   function Formatted_Rows (Row_Texts : Row_Text_Cache) return Natural is
     (Natural (Row_Texts.Rows.Length));

   function Build_Snapshot
     (Model : Files.Model.Window_Model)
      return View_Snapshot is
     (Build_Snapshot (Model, Files.Settings.Default_Settings));

   function Label_Render_Color
     (Label : Files.Preference_Types.Color_Label)
      return Guikit.Draw.Render_Color
     renames Files.Rendering.Labels.Label_Render_Color;

   function Folder_Contents_Text (Info : Info_Snapshot) return String is
     (Ada.Strings.Unbounded.To_String (Files.Rendering.Labels.Testing.Folder_Contents_Text (Info)));

   function Exposure_Text (Photo : Files.Extra_Info.Photo_Info) return String is
     (Ada.Strings.Unbounded.To_String (Files.Rendering.Labels.Testing.Exposure_Text (Photo)));

   function Location_Text (Photo : Files.Extra_Info.Photo_Info) return String is
     (Ada.Strings.Unbounded.To_String (Files.Rendering.Labels.Testing.Location_Text (Photo)));

   function Any_Overlay_Open (Snapshot : View_Snapshot) return Boolean
     renames Files.Rendering.Geometry.Any_Overlay_Open;

   function Build_Snapshot_At
     (Model    : Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Now      : Ada.Calendar.Time)
      return View_Snapshot is
   begin
      return Result : View_Snapshot do
         Build_Snapshot_Into (Result, Model, Settings, Now);
      end return;
   end Build_Snapshot_At;

   function Build_Snapshot_Keeping_Rows
     (Model     : Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Rows_From : View_Snapshot)
      return View_Snapshot is
      Source : View_Snapshot := Rows_From;
   begin
      return Result : View_Snapshot do
         Copy_Rows (Result, Source);
         --  Whatever the favorites and labels were: reading them again is
         --  right either way.
         Build_Snapshot_Into
           (Result, Model, Settings, Rows_From.Now, Keep_Rows => True, Path_References_Changed => True);
      end return;
   end Build_Snapshot_Keeping_Rows;

   function Overlay_Open
     (Snapshot : View_Snapshot;
      Overlay  : Files.UI_Types.Input_Overlay)
      return Boolean renames Files.Rendering.Overlay_Open;

end Files.Rendering.Testing;

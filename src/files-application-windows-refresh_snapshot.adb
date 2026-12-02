separate (Files.Application.Windows)
procedure Refresh_Snapshot (Runtime : in out Runtime_Window) is
begin
   --  A step that replaced the items (a navigation, a reload) and then
   --  reveals or lays out in that same step must see them in group order:
   --  For_Each_Window only regroups before each step. A no-op when banded.
   Files.Controller.Sync_Grouping (Runtime.Model, Runtime.Settings);
   Files.Application.Snapshot_Slots.Refresh
     (Runtime.View, Runtime.Model, Runtime.Settings, Ada.Real_Time.Clock, Ada.Calendar.Clock);
end Refresh_Snapshot;

with Files.Rendering.Geometry;

package body Files.Rendering.Layouts.Details is

   use Files.Rendering.Geometry;

   function Details_Header_Geometry
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Details_Header_Layout
 is separate;

   function Reorder_Drop_Slot
     (Snapshot : View_Snapshot;
      Header   : Details_Header_Layout;
      X        : Natural)
      return Positive
   is
      use type Files.Preference_Types.Detail_Column;
   begin
      for Slot in Snapshot.Detail_Column_Order'Range loop
         declare
            Column : constant Files.Preference_Types.Detail_Column := Snapshot.Detail_Column_Order (Slot);
         begin
            if Column /= Files.Preference_Types.Name_Column
              and then Header.Columns (Column).Visible
              and then X < Guikit.Layout.Saturating_Add (Header.Columns (Column).X, Header.Columns (Column).Width)
            then
               return Slot;
            end if;
         end;
      end loop;
      return Files.Preference_Types.Detail_Column_Count;
   end Reorder_Drop_Slot;

end Files.Rendering.Layouts.Details;

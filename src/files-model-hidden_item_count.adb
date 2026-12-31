separate (Files.Model)
function Hidden_Item_Count
  (Model : Window_Model)
   return Natural
is
begin
   --  Counted with the visible-row map, which every write to the items
   --  invalidates: a rebuild asks for it on every frame. The listing
   --  counted those it left out; results are no listing.
   Support.Ensure_Visible_Map (Model);
   return Model.Hidden_Items + (if Model.Search_Results_Active then 0 else Model.Directory_Signature.Left_Out);
end Hidden_Item_Count;

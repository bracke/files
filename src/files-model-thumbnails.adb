with Files.Model.Support;
package body Files.Model.Thumbnails is

   procedure Attach_Ready
     (Model    : in out Window_Model;
      Wants    : not null access function (Item : Files.Items.Directory_Item) return Boolean;
      Read     : not null access procedure (Item : in out Files.Items.Directory_Item; Found : out Boolean);
      Limit    : Positive;
      Attached : out Natural)
   is
      Count  : constant Natural := Natural (Model.Items.Length);
      Asked  : Natural := 0;
      Index  : Natural := Model.Thumbnail_Scan_Next;
   begin
      Attached := 0;
      if Count = 0 then
         return;
      end if;
      for Step in 1 .. Count loop
         exit when Asked >= Limit;
         Index := (if Index >= Count then 1 else Index + 1);
         if not Model.Items (Index).Thumbnail_Available and then Wants (Model.Items (Index)) then
            Asked := Asked + 1;
            declare
               Item  : Files.Items.Directory_Item := Model.Items.Element (Index);
               Found : Boolean;
            begin
               Read (Item, Found);
               if Found then
                  --  visible-rows-safe: only the item's thumbnail changes,
                  --  which no visible row is filtered or sorted by.
                  Model.Items.Replace_Element (Index, Item);
                  Attached := Attached + 1;
               end if;
            end;
         end if;
      end loop;
      Model.Thumbnail_Scan_Next := Index;
      if Attached > 0 then
         Support.Touch (Model);
      end if;
   end Attach_Ready;

end Files.Model.Thumbnails;

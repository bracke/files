with Files.Items;
--  Thumbnails that become ready after the listing was shown: a background
--  read makes a folder's missing thumbnails one by one, and each is shown
--  as soon as it is written rather than when the whole folder is done.
package Files.Model.Thumbnails is

   --  Give up to Limit loaded items still without a thumbnail the one Read
   --  finds for them, carrying on where the last call stopped. Items Wants
   --  refuses are passed over and not counted.
   --
   --  @param Model Model whose items are updated.
   --  @param Wants Whether an item may get a thumbnail at all.
   --  @param Read Sets an item's thumbnail fields when its thumbnail is
   --  ready.
   --  @param Item The item Wants or Read is asked about.
   --  @param Found Whether Read found the item's thumbnail ready.
   --  @param Limit The most items Read is asked about.
   --  @param Attached How many items got a thumbnail.
   procedure Attach_Ready
     (Model    : in out Window_Model;
      Wants    : not null access function (Item : Files.Items.Directory_Item) return Boolean;
      Read     : not null access procedure (Item : in out Files.Items.Directory_Item; Found : out Boolean);
      Limit    : Positive;
      Attached : out Natural);

end Files.Model.Thumbnails;

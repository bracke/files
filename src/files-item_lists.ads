with Files.Media_Facts;
with Ada.Strings.Unbounded;
with Files.File_Types;
with Files.Items;
with Files.Types;

--  Directory items built and ordered without touching the disk: the model's
--  placeholders and fallback rows, and the display order it keeps a listing
--  in. Files.File_System, which reads the disk, renames these for its own
--  listings and callers.
package Files.Item_Lists is

   --  Build an item value from its name alone, for placeholders, fallback
   --  rows and tests. Its filetype and icon come from the built-in settings
   --  when not given, and it is hidden when its name starts with a dot: no
   --  host attribute is read.
   --
   --  @param Parent_Path Parent directory path.
   --  @param Name Item name.
   --  @param Kind Filesystem item kind.
   --  @param Filetype Filetype identifier ("" detects it from the name).
   --  @return Directory item value.
   function Make_Item
     (Parent_Path : String;
      Name        : String;
      Kind        : Files.Types.Item_Kind;
      Filetype    : String := "")
      return Files.Items.Directory_Item;

   --  Make_Item with the filetype and icon worked out by Classes, as a
   --  listing classified by them would: for a row that has no entry on disk
   --  yet (the new item being named), so it is hidden when its name starts
   --  with a dot -- the host's hidden attribute is a question for an entry
   --  that exists.
   --
   --  @param Parent_Path Parent directory path.
   --  @param Name Item name.
   --  @param Kind Filesystem item kind.
   --  @param Classes Filetype and icon maps (Files.Settings.Classification_Of).
   --  @return Directory item value.
   function Make_Item
     (Parent_Path : String;
      Name        : String;
      Kind        : Files.Types.Item_Kind;
      Classes     : Files.File_Types.Classification)
      return Files.Items.Directory_Item;

   --  Sort Items in place into the display order for the given sort field and
   --  direction. Shared by directory loading and by the window model so that
   --  keyboard navigation follows exactly the order shown on screen, in either
   --  sort direction.
   --
   --  @param Items Item vector reordered in place.
   --  @param Field Sort field to order by.
   --  @param Ascending Ascending order when True, descending when False.
   --  @param Folder_Bytes When given, asked for each folder's full size (all
   --    it holds) while sorting by size: a folder it knows sorts among the
   --    files by that size, one it does not stays after everything sized.
   --  @param Path A folder's path, given to Folder_Bytes.
   --  @param Bytes The folder's full size, set by Folder_Bytes when it
   --    returns True.
   --  @param Facts_Of When given, asked what is known of each file while
   --    sorting by length, artist or dimensions.
   procedure Sort_Items
     (Items        : in out Files.Items.Item_Vectors.Vector;
      Field        : Files.Types.Sort_Field;
      Ascending    : Boolean;
      Folder_Bytes : access function
        (Path : Ada.Strings.Unbounded.Unbounded_String; Bytes : out Long_Long_Integer) return Boolean := null;
      Facts_Of     : access function
        (Path : Ada.Strings.Unbounded.Unbounded_String) return Files.Media_Facts.Facts := null);

end Files.Item_Lists;

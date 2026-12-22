with Files.File_Types;
with Files.Items;
with Files.Types;

--  Folders opened in place in the Details list, as in Dolphin: an opened
--  folder's items follow it, a level deeper, and sort among themselves as
--  the list does. They are this folder's view only: leaving the folder,
--  grouping the list or showing icons closes them all.
package Files.Model.Expansion is

   --  Whether the list can open folders in place now: the Details view of a
   --  folder, not grouped, not search results, the Recent view or the trash.
   --
   --  @param Model Model to inspect.
   --  @return True when a folder in the list can be opened in place.
   function Allowed (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @param Path A folder's full path.
   --  @return True when the folder is open in place.
   function Is_Expanded (Model : Window_Model; Path : String) return Boolean;

   --  @param Model Model to inspect.
   --  @return The full paths of the folders open in place, in path order.
   function Expanded_Paths (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  Open the folder at Path in place with its items as listed; the
   --  selection and the scroll are kept. Nothing unless Allowed.
   --
   --  @param Model Model to update.
   --  @param Path A listed folder's full path.
   --  @param Items The folder's items, as Files.File_System lists them.
   --  @param Classes How they were classified, to list them again with.
   --  @param Options How they were listed, to list them again with.
   procedure Expand
     (Model   : in out Window_Model;
      Path    : String;
      Items   : Files.Items.Item_Vectors.Vector;
      Classes : Files.File_Types.Classification;
      Options : Files.Types.Listing_Options);

   --  Close the folder at Path, and every folder open inside it. A selected
   --  item that goes with them hands its selection to the folder.
   --
   --  @param Model Model to update.
   --  @param Path An open folder's full path.
   procedure Collapse (Model : in out Window_Model; Path : String);

   --  Note the items of an open folder as listed again, for the listing of
   --  the folder shown that follows (Files.Refresh.Reinstall_Listing): the
   --  items in view change with that listing.
   --
   --  @param Model Model to update.
   --  @param Path An open folder's full path.
   --  @param Items Its items as listed now.
   procedure Note_Listed
     (Model : in out Window_Model;
      Path  : String;
      Items : Files.Items.Item_Vectors.Vector);

   --  Forget the open folder at Path (gone, or no longer readable), and
   --  those inside it, for the listing that follows.
   --
   --  @param Model Model to update.
   --  @param Path An open folder's full path.
   procedure Forget (Model : in out Window_Model; Path : String);

   --  Forget every open folder, for a listing that is not the folder's own
   --  (search results).
   --
   --  @param Model Model to update.
   procedure Forget_All (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return How the open folders are classified when listed again.
   function Classes (Model : Window_Model) return Files.File_Types.Classification;

   --  @param Model Model to inspect.
   --  @return How the open folders are listed again.
   function Options (Model : Window_Model) return Files.Types.Listing_Options;

end Files.Model.Expansion;

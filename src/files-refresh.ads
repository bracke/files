with Files.File_System.Search;
with Files.Operation_Results;
with Files.Model;
with Files.Settings;
with Files.Items;
with Files.File_System_Types;
with Files.UI_Types;
with Files.Types;

--  Nonmodal directory reads execute outside the UI process; the folder
--  watch that asks for them is the child Files.Refresh.Watch.
package Files.Refresh is
   --  @param Model Window to refresh without waiting for storage.
   --  @param Settings Immutable directory settings snapshot.
   --  @param Force Read the listing even when its directory signature is unchanged.
   --  @param Select_Name Preferred selection, or empty to retain the current selection.
   --  @param Select_Path Full path to select, winning over Select_Name.
   --  @param Search_Again While the window shows search results, search
   --    again for its query in its scope (a forced read) rather than list
   --    the folder in their place, which ends the search (as the Refresh
   --    command does). The search's notice shows unless an error set
   --    before the read is kept. A stopped search is not run again: only
   --    the items its results show are read.
   --  @param Shown_Only With Search_Again, as an operation among the results
   --    asks: a content search, which may take minutes, is not run again
   --    either.
   --  @return Immediate launch result; Advance later applies a matching snapshot.
   function Start
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Force : Boolean := False;
      Select_Name : String := "";
      Select_Path : String := "";
      Search_Again : Boolean := False;
      Shown_Only : Boolean := False) return Files.Operation_Results.Operation_Result;

   --  Search below the window's folder for what is typed and chosen
   --  (Files.Model.Filtering.Query), in a helper: the view turns to the
   --  results at once, none yet, and Advance adds what is found as it is
   --  found. A search still going on for the window ends.
   --
   --  @param Model Window to search in, showing a folder or its results.
   --  @param Settings Immutable settings snapshot.
   --  @param Scope By name or by content.
   --  @return Immediate launch result.
   function Start_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope) return Files.Operation_Results.Operation_Result;

   --  End the search going on for the results shown: they keep what was
   --  found, with a notice that not everything was searched. They are not
   --  searched for again on their own from then on: a reload reads again
   --  only the items shown. A no-op when no search is going on.
   --
   --  @param Model Window whose search to stop.
   procedure Stop_Search (Model : in out Files.Model.Window_Model);

   --  Put a fresh listing of the view in place of the items shown -- the
   --  one way a view read again is installed: a folder, the Recent view or
   --  search results, read again here after an operation, by the
   --  background refresh or by an operation's helper, or a new search's
   --  results -- keeping where the user was:
   --  the selection (or the item asked for), the scroll, the info pane on
   --  the same item and a Quick Look whose item is still there; and noting
   --  the signature the watch compares with, and the images still lacking a
   --  thumbnail as a forced background listing owed
   --  (Files.Model.Note_Owed_Refresh) when the listing deferred them. It
   --  ends as every view shown anew does: the error line set to Error_Line
   --  and the selected item's details read (Ensure_Selected_Item_Extra).
   --
   --  @param Model Window whose view is read again.
   --  @param Items The fresh listing.
   --  @param Signature The listed folder's signature.
   --  @param Recent The items are the Recent view's.
   --  @param Searched Filter_Here for a folder listing; else the scope the
   --    items answer Query in, as search results.
   --  @param Query The query search results answer (noted with them).
   --  @param New_Results The items answer a new search: noted as results
   --    afresh, with no place in them to keep.
   --  @param Select_Path Full path to select, winning over the rest.
   --  @param Select_Name Leaf name to select, winning over Keep_Selection.
   --  @param Keep_Selection Select again what was selected.
   --  @param Fresh_Details The info pane reads the item's details again (a
   --    forced reload: a settings change, an explicit refresh).
   --  @param Owe_Thumbnails The listing deferred thumbnails: missing ones
   --    are owed to a background listing.
   --  @param Show_Hidden Settings.Show_Hidden_Files, for the details read.
   --  @param Error_Line The error line the view is shown with: "", a
   --    search's notice, or an error kept from before the read.
   procedure Reinstall_Listing
     (Model          : in out Files.Model.Window_Model;
      Items          : Files.Items.Item_Vectors.Vector;
      Signature      : Files.File_System_Types.Directory_Signature;
      Recent         : Boolean := False;
      Searched       : Files.UI_Types.Search_Scope := Files.UI_Types.Filter_Here;
      Query          : String := "";
      New_Results    : Boolean := False;
      Select_Path    : String := "";
      Select_Name    : String := "";
      Keep_Selection : Boolean := True;
      Fresh_Details  : Boolean := False;
      Owe_Thumbnails : Boolean := False;
      Show_Hidden    : Boolean;
      Error_Line     : String := "");

   --  How every listing shown in a view ends -- a folder a view moved to
   --  (Files.Operations.Support.Load_And_Show) or a view read again
   --  (Reinstall_Listing): the signature the watch compares with stored,
   --  the images still lacking a thumbnail owed to a forced background
   --  listing (Files.Model.Note_Owed_Refresh) when the listing deferred
   --  them, the error line set to Error_Line (only when it differs) and the
   --  selected item's details read (Ensure_Selected_Item_Extra).
   --
   --  @param Model Window whose view shows Items.
   --  @param Items The listing shown.
   --  @param Signature The listed folder's signature.
   --  @param Owe_Thumbnails The listing deferred thumbnails.
   --  @param Error_Line The error line the view is shown with.
   --  @param Show_Hidden Settings.Show_Hidden_Files, for the details read.
   procedure Settle_Listed
     (Model          : in out Files.Model.Window_Model;
      Items          : Files.Items.Item_Vectors.Vector;
      Signature      : Files.File_System_Types.Directory_Signature;
      Owe_Thumbnails : Boolean;
      Error_Line     : String;
      Show_Hidden    : Boolean);

   --  How a view whose folder was found unchanged ends -- checked here
   --  (Files.Operations.Refresh_If_Changed) or by the background read
   --  (Advance): the signature the watch compares with stored, the error
   --  line set to Error_Line (only when it differs) and the selected item's
   --  details read, as Settle_Listed ends.
   --
   --  @param Model Window whose view is unchanged.
   --  @param Signature The folder's signature now.
   --  @param Error_Line The error line the view is shown with.
   --  @param Show_Hidden Settings.Show_Hidden_Files, for the details read.
   procedure Settle_Unchanged
     (Model       : in out Files.Model.Window_Model;
      Signature   : Files.File_System_Types.Directory_Signature;
      Error_Line  : String;
      Show_Hidden : Boolean);

   --  @param Model Window owning a pending read.
   --  @param Settings Current settings used to reject stale results.
   --  @return True when a new listing was applied.
   function Advance
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Boolean;

   --  Relaunch a reload that Advance had to discard because the listing
   --  context moved while it ran (see Files.Model.Note_Owed_Refresh). Call it
   --  from the window's poll; it does nothing while a read is in flight, and
   --  Start's usual policy decides when an owed unforced reload may run.
   --
   --  @param Model Window that may owe a reload of its current view.
   --  @param Settings Current directory settings.
   procedure Resume_Owed
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model);

   --  @param Model Window whose pending read to stop without waiting.
   procedure Cancel (Model : in out Files.Model.Window_Model);

   --  A modal job begins (an operation helper, a paste): the read in flight
   --  is released, not dropped -- the job's own reload may not cover it, so
   --  it is owed (with its own Force, but not the item it was to select: the
   --  job selects its own) and Resume_Owed starts it again once the job is
   --  done, unless the job's own snapshot of the view settles it first. A
   --  read of a folder the window has since left is owed to nothing; one
   --  whose request cannot be read is owed forced. A no-op when no read is
   --  in flight. A search still going on is stopped (Stop_Search), not owed:
   --  what it found stays.
   --
   --  @param Model Window starting a modal job.
   procedure Owe_In_Flight (Model : in out Files.Model.Window_Model);

   --  @param Directory Private refresh request/result directory.
   procedure Run_Helper (Directory : String);

   --  Compute and cache the selected item's "extra info" (folder child count,
   --  document counts, symlink target) when the info pane wants it and it has
   --  not been computed yet. Called after input so the info pane can show the
   --  detail without every item paying for it on load. A no-op when the info
   --  pane is closed, nothing is selected, or the value is already cached --
   --  and in a window (Background_Transfers), whose loop reads it off the UI
   --  thread through Files.Application.Window_Polls.Poll_Selected_Item_Extra
   --  instead.
   --
   --  @param Model Window model whose selected item is updated in place.
   --  @param Show_Hidden Whether the listing shows hidden entries
   --    (Settings.Show_Hidden_Files): a folder's count includes them only then.
   procedure Ensure_Selected_Item_Extra
     (Model       : in out Files.Model.Window_Model;
      Show_Hidden : Boolean);

   --  How a view's folder is read again: deferring its images' thumbnails,
   --  as a reload done in the window (it must not decode each new image
   --  while the UI waits), always or only when the folder changed (a
   --  change check done in the window, Operations.Refresh_If_Changed); or
   --  generating them, and only when the folder changed or the read is
   --  forced, as the background read does.
   type Folder_Read is
     (Load_Deferring_Thumbnails,
      Load_If_Changed_Deferring_Thumbnails,
      Load_If_Changed_Generating_Thumbnails);

   --  A view read again (Read_View).
   type View_Read is record
      --  The read worked (a folder found unchanged did too).
      Success   : Boolean := False;
      --  Items holds a fresh listing.
      Reloaded  : Boolean := False;
      Items     : Files.Items.Item_Vectors.Vector;
      --  The listed folder's signature; the previous one where the read
      --  takes none (the Recent view) or failed.
      Signature : Files.File_System_Types.Directory_Signature;
      --  A search's notice: cut short, or something went unsearched.
      Notice    : Files.Types.UString;
      --  How many files and folders a search looked at.
      Looked_At : Natural := 0;
      --  Why the read failed, or "".
      Error_Key : Files.Types.UString;
   end record;

   --  The one way a view is read again, here after an operation or by the
   --  background read: search results are searched again for their query
   --  in their scope (Search_View), the Recent view is
   --  rebuilt from the recent paths (Load_Recent_Items), and a folder is
   --  listed as Folder says.
   --
   --  @param Root The view's folder ("" for the Recent view).
   --  @param Query The query search results answer.
   --  @param Searched Filter_Here for a folder listing; else the results' scope.
   --  @param Recent The view is the Recent view.
   --  @param Settings Settings to list, search or rebuild with.
   --  @param Previous The view's signature before the read.
   --  @param Folder How a folder is read.
   --  @param Force With a Load_If_Changed mode: read the folder even when
   --    its signature is unchanged.
   --  @return The read.
   function Read_View
     (Root     : String;
      Query    : String;
      Searched : Files.UI_Types.Search_Scope;
      Recent   : Boolean;
      Settings : Files.Settings.Settings_Model;
      Previous : Files.File_System_Types.Directory_Signature;
      Folder   : Folder_Read;
      Force    : Boolean := True)
      return View_Read;

private

   --  The search a view's results come from (File_System.Search.Search_Folder)
   --  with what the settings say: how items are classified and sorted, and
   --  which of them have the label the query asks for.
   --
   --  @param Root The view's folder.
   --  @param Query What to search for (Files.Filter_Terms).
   --  @param Scope By name or by content.
   --  @param Settings Settings to search with.
   --  @param Report Told what is found so far, as the search goes on.
   --  @return The results, or why the search failed.
   function Search_View
     (Root     : String;
      Query    : String;
      Scope    : Files.UI_Types.Tree_Search_Scope;
      Settings : Files.Settings.Settings_Model;
      Report   : access procedure (Found : Files.Items.Item_Vectors.Vector) := null)
      return Files.File_System.Search.Folder_Search_Result;

   --  Publish what a new search has found since its last batch, for the
   --  window to add (Advance).
   --
   --  @param Directory The search's private request/result directory.
   --  @param Index Which batch it is, counted from 1.
   --  @param Items The items found.
   procedure Publish_Batch
     (Directory : String;
      Index     : Positive;
      Items     : Files.Items.Item_Vectors.Vector);

   --  How many background reads Advance has dropped unshown -- found stale
   --  (another folder, a modal job, the listing moved, settings or search
   --  no longer matching) or cancelled -- since the program started. It
   --  wraps; tests compare it before and after collecting a read, to tell
   --  a read that landed from one dropped and owed again.
   --
   --  @return The wrapping count of dropped reads.
   function Dropped_Reads return Natural;

   --  How many background reads Advance has collected but not shown since
   --  the program started: the helper reported a failure, or reading its
   --  answer raised. It wraps; tests compare it before and after collecting
   --  a read, as a kept error line survives a failed read unchanged and
   --  would let one pass for a read that landed.
   --
   --  @return The wrapping count of failed reads.
   function Failed_Reads return Natural;

   --  How many background reads Start has launched since the program
   --  started. It wraps; tests compare it before and after a step, to tell
   --  one read from a read started, made stale and started again.
   --
   --  @return The wrapping count of reads launched.
   function Reads_Started return Natural;

   --  How many listings Reinstall_Listing has installed since the program
   --  started -- a background read's, an operation helper's snapshot, an
   --  operation's own reload. It wraps; tests compare it before and after a
   --  step, to tell a view installed from one left as it was.
   --
   --  @return The wrapping count of listings installed.
   function Listings_Installed return Natural;

   --  The Recent view's items: each recorded recent path loaded
   --  (Files.File_System.Load_Item) in most-recent-first order, one that no
   --  longer resolves left out. The one way the view is built (Read_View),
   --  whether navigated to, refreshed after a change, or reloaded by a
   --  background refresh.
   --
   --  @param Settings Settings holding the recent paths and used to classify.
   --  @return The loaded items.
   function Load_Recent_Items (Settings : Files.Settings.Settings_Model) return Files.Items.Item_Vectors.Vector;

   --  Whether a finished background read still answers the view Model
   --  shows: the same folder (or the Recent view), the listing not moved
   --  since it was asked (Context_Revision), the same listing settings, and
   --  -- for a search read again -- the results the window still shows, for
   --  the same scope and query. A read that does not is dropped (and owed
   --  again when it was of this folder).
   --
   --  @param Model The window the read was for.
   --  @param Settings The settings in force now.
   --  @param Root The folder the read was of ("" for Recent).
   --  @param Recent Whether it read the Recent view.
   --  @param Context_Revision The listing revision it was asked at.
   --  @param Read_Settings The settings it read with.
   --  @param Searched The scope it searched again, Filter_Here for a listing.
   --  @param Query The query it searched for.
   --  @return True when the read answers the view.
   function Answers_View
     (Model            : Files.Model.Window_Model;
      Settings         : Files.Settings.Settings_Model;
      Root             : String;
      Recent           : Boolean;
      Context_Revision : Natural;
      Read_Settings    : Files.Settings.Settings_Model;
      Searched         : Files.UI_Types.Search_Scope;
      Query            : String) return Boolean;

   --  A real directory request carries absolute filesystem paths. The Recent
   --  view is synthetic, so both path fields are deliberately empty there.
   function Request_Paths_Are_Consistent
     (Root, Previous_Path : String;
      Recent              : Boolean) return Boolean;

end Files.Refresh;

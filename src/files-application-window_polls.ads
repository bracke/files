with Ada.Real_Time;
with Files.Application.Film_Pictures;
with Files.Model;
with Files.Preference_Types;
with Files.Settings;

--  What the shown window needs read for it beside its input: details,
--  folder sizes and Quick Look images, read off the UI thread and handed to
--  the model once they are in (or, with no helpers, read at once), and the
--  volume's free space and the info pane's account names, sampled before a
--  frame is drawn. Driven by the window loop and by what changes the
--  selection; nothing here is an operation the user started.
package Files.Application.Window_Polls is

   --  Connect to Server: start reaching the address the model asks for, and
   --  install what became of it (Files.Model.Network.Set_Connection).
   --
   --  @param Model The window's model.
   --  @param Owner The window's key.
   procedure Poll_Connection
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key);

   --  Ensure_Selected_Item_Extra for a window: the details are read by
   --  Files.Application.Extra_Info_Reader's worker, asked for here and taken on a later
   --  poll once read.
   --
   --  The request names the item's revision, so details read for a file
   --  since rewritten and relisted are not applied to the new item.
   --
   --  @param Model Window model whose selected item is updated in place.
   --  @param Owner Which window asks (one read in flight per window).
   --  @param Show_Hidden Whether the window shows hidden entries
   --    (Settings.Show_Hidden_Files): a folder's count includes them only
   --    then. True, for a caller without settings, counts every entry.
   --  A checksum asked for (Info_Pane.Request_Checksum) is read here too.
   procedure Poll_Selected_Item_Extra
     (Model       : in out Files.Model.Window_Model;
      Owner       : Files.Application.Window_Key;
      Show_Hidden : Boolean := True);

   --  The folder tree's children a window asked for
   --  (Files.Model.Tree_Panel.Request_Children): read by
   --  Files.Application.Tree_Reader's worker, asked for here and attached on
   --  a later poll once read (Files.Operations.Tree.Apply_Tree_Children),
   --  one node at a time.
   --
   --  @param Model Window model whose tree is updated in place.
   --  @param Settings The window's settings (hidden entries, sort, types).
   --  @param Owner Which window asks.
   procedure Poll_Tree_Children
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Owner    : Files.Application.Window_Key);

   --  Publish the folder sizes the window's measurement helper has finished,
   --  for its current selection, after letting it make progress.
   --
   --  @param Model Window model whose measurements to poll.
   procedure Poll_Folder_Sizes (Model : in out Files.Model.Window_Model);

   --  While a background read makes the folder's missing thumbnails, show
   --  each one written since the last pass, so they appear one by one
   --  instead of all at once when the read ends.
   --
   --  @param Model Window model whose items to give their thumbnails.
   procedure Poll_Ready_Thumbnails (Model : in out Files.Model.Window_Model);

   --  Give an open print dialog its printers and page count, start the job it
   --  asked for, and tell the preview what became of that.
   --
   --  @param Model Window model whose printing to follow.
   --  @param Owner Which window prints.
   procedure Poll_Printing
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key);

   --  Have files handed to the desktop as asked (Files.Model.Handover), off
   --  this thread, and install what became of it.
   --
   --  @param Model Model that asks.
   --  @param Owner The window's key.
   procedure Poll_Handover
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key);

   --  Have what is in the trash for longer than Days deleted, off this
   --  thread: as the window opens, as the setting changes and once an hour.
   --  Labels of what is gone are forgotten with it.
   --
   --  @param Model Model told what is gone.
   --  @param Owner The window's key.
   --  @param Days How many days an item stays (Settings.Trash_Days).
   --  @param Checked When this was last done.
   --  @param Checked_Days For how many days.
   procedure Poll_Old_Trash
     (Model        : in out Files.Model.Window_Model;
      Owner        : Files.Application.Window_Key;
      Days         : Files.Settings.Trash_Age;
      Checked      : in out Ada.Real_Time.Time;
      Checked_Days : in out Files.Settings.Trash_Age);

   --  Give the prompt for what to extract of an archive the names in it, and
   --  the one for what to change of a song what it says, once they are read.
   --
   --  @param Model Window model whose prompt to follow.
   --  @param Owner Which window asks.
   procedure Poll_Archive_Names
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key);

   --  Give the prompt for what to do with two folders how they differ, once
   --  they are compared.
   --
   --  @param Model Window model whose prompt to follow.
   --  @param Owner Which window asks.
   procedure Poll_Folder_Comparison
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key);

   --  Give a paste under way the size of all it copies, once that is added
   --  up.
   --
   --  @param Model Window model whose paste to follow.
   --  @param Owner Which window asks.
   procedure Poll_Copy_Size
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key);

   --  Hand the open Quick Look preview its decoded image once the decoder
   --  has it (Quick_Look.Preparation.Prepare asked for it), and a long
   --  text's preview the lines counted in its whole file.
   --
   --  @param Model Window model whose preview to complete.
   --  @param Owner Which window asks (one decode in flight per window).
   --  @param Zooming The zoom slider is held: a document's page is drawn, and
   --  an image decoded, for the zoom it is let go at, not for each on the way.
   procedure Poll_Quick_Look
     (Model   : in out Files.Model.Window_Model;
      Owner   : Files.Application.Window_Key;
      Zooming : Boolean := False);

   --  Play the music file or film previewed as its sound bar asks, and tell the bar
   --  whether the file plays at all, how long it is and how far it has got.
   --  A preview closed, or showing another file, falls silent.
   --
   --  @param Model Window model whose sound to follow.
   --  @param Owner Which window asks.
   --  @param Film What the window shows of a film, kept between polls.
   --  @param Changed Whether Film has another picture now.
   --  @param Holding The bar's position is held: it stays under the pointer.
   procedure Poll_Sound
     (Model   : in out Files.Model.Window_Model;
      Owner   : Files.Application.Window_Key;
      Film    : in out Files.Application.Film_Pictures.Film_View;
      Changed : out Boolean;
      Holding : Boolean := False);

   --  The status bar's totals mode. While it is Chosen and the view shows
   --  sizes (not the large icons): ask for the full size of every listed
   --  folder not measured yet, then publish those measured since the last
   --  pass and the size so far of the one being counted. Otherwise forget
   --  them all. Asks for nothing while what it last asked for still stands,
   --  or while a read or job is under way.
   --
   --  @param Model Window model whose listing totals to poll.
   --  @param Chosen Whether the totals mode is selected (Show_Item_Totals).
   procedure Poll_Listing_Totals (Model : in out Files.Model.Window_Model; Chosen : Boolean);

   --  While the Details list shows a media column: ask for what the listed
   --  pictures, sounds and films say of themselves, a batch at a time, and
   --  publish what was read. Otherwise forget it all.
   --
   --  @param Model Window model whose rows show it.
   --  @param Visible The Details list's columns shown.
   --  @param Owner Which window asks.
   procedure Poll_Media_Details
     (Model   : in out Files.Model.Window_Model;
      Visible : Files.Preference_Types.Detail_Column_Visibility;
      Owner   : Files.Application.Window_Key);

   --  Refresh the cached recursive folder size for the current selection.
   --
   --  Request uncached selected directories from a helper process and prune
   --  stale cached totals. The frame loop publishes completed measurements for
   --  the info pane and selection total. Never traverses directories here.
   --
   --  @param Model Window model whose folder-size cache is updated.
   procedure Update_Folder_Size (Model : in out Files.Model.Window_Model);

   --  Sample the current directory's volume space into Model when its last
   --  sample is stale (Files.Model.Status_Samples.Volume_Space_Is_Current),
   --  and, once per folder, whether its paths are matched without regard to
   --  case (Status_Samples.Set_Name_Folding), so the snapshot shows the one
   --  and matches favorites and labels by the other without querying the
   --  disk itself.
   --
   --  @param Model Window model whose current directory is sampled.
   procedure Sample_Volume_Space
     (Model : in out Files.Model.Window_Model);

   --  Sample what the host offers (a trash folder, permission and ownership
   --  editing) into Model when its last sample is stale
   --  (Files.Model.Status_Samples.Host_Is_Current), so the commands' status
   --  and the snapshot read it without asking the host on every build.
   --
   --  @param Model Window model to sample for.
   procedure Sample_Host
     (Model : in out Files.Model.Window_Model);

   --  Resolve the owner and group names of the items the info pane lists into
   --  Model (Files.Model.Status_Samples.Set_Account_Name), so the snapshot
   --  shows names without an NSS lookup of its own. Does nothing while the
   --  model is unchanged since the last sample, or when the info pane shows
   --  no item.
   --
   --  @param Model Window model whose info-pane items are sampled.
   procedure Sample_Account_Names
     (Model : in out Files.Model.Window_Model);

end Files.Application.Window_Polls;

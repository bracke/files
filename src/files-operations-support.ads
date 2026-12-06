with Ada.Strings.Unbounded;

with Files.File_System;
with Files.Jobs.Copy_Context;
with Files.Model;
with Files.Settings;
with Files.Types;
with Files.Undo.History;

--  Internal helpers shared by the Files.Operations subunits (one per operation).
--  A private child so only the Files.Operations hierarchy can see it; the public
--  Operation_Result/Operation_Status types come from the parent spec.
private package Files.Operations.Support is

   --  The empty open action (no executable, no arguments), used as the default
   --  Action for results that do not launch anything.
   --
   --  @return An open action with an empty executable and no arguments.
   function Empty_Action return Files.Settings.Open_Action;

   --  Construct an Operation_Result, folding an open action's fields into the
   --  flat result record.
   --
   --  @param Status Operation status to report.
   --  @param Error_Key Localisation key for an error, or "" when none.
   --  @param Path Path the result refers to, or "" when none.
   --  @param Action Open action whose fields are folded into the result.
   --  @param Attempted Whether a launch was attempted.
   --  @param Found Whether the executable was found.
   --  @param Exit_Known Whether an exit status is known.
   --  @param Exit_Status The child exit status when known.
   --  @return The assembled operation result.
   function Make_Result
     (Status      : Operation_Status;
      Error_Key   : String := "";
      Path        : String := "";
      Action      : Files.Settings.Open_Action := Empty_Action;
      Attempted   : Boolean := False;
      Found       : Boolean := False;
      Exit_Known  : Boolean := False;
      Exit_Status : Integer := 0)
      return Operation_Result;

   --  Set the model error and return a disabled result for a command that is not
   --  currently applicable.
   --
   --  @param Model Window model whose error state is set.
   --  @param Error_Key Localisation key for the disabled reason.
   --  @return A disabled operation result carrying Error_Key.
   function Disabled
     (Model     : in out Files.Model.Window_Model;
      Error_Key : String)
      return Operation_Result;

   --  An operation that failed: Error_Key said on Model's error line, and
   --  the failure naming it and Path.
   --
   --  @param Model Window model whose error line says it.
   --  @param Error_Key Why the operation failed.
   --  @param Path The path the failure names, or "".
   --  @return Operation_Failed with Error_Key and Path.
   function Failed
     (Model     : in out Files.Model.Window_Model;
      Error_Key : String;
      Path      : String := "")
      return Operation_Result;

   --  Reload the model's current directory, optionally selecting Select_Name or
   --  restoring the complete current selection, and refresh its signature.
   --  Search results are searched again instead, in the same scope, so an
   --  operation run on them leaves them shown, brought up to date; their
   --  names are not unique, so they keep the selection by path, and only
   --  Select_Path picks an item among them.
   --
   --  @param Model Window model whose current directory is reloaded.
   --  @param Settings Settings model used to classify the reload.
   --  @param Select_Name Item name to re-select after reload, or "" for none.
   --  @param Preserve_Selection Restore all current selected paths when no
   --    Select_Name is supplied.
   --  @param Select_Path Full path of the item to select, winning over
   --    Select_Name: an item an operation made beside its source, which is
   --    selected where the reloaded view lists it and nowhere else.
   --  @return Success result, or a failed result when the reload fails.
   function Reload_Current_Directory
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Select_Name : String := "";
      Preserve_Selection : Boolean := False;
      Select_Path : String := "")
      return Operation_Result;

   --  A batch (duplicate, extract, links) stopped by a failure: when some
   --  of it was already written the listing is reloaded so that output shows
   --  (and the error survives the reload), otherwise only the error is set.
   --  @param Model Window that ran the batch.
   --  @param Settings Directory settings for the reload.
   --  @param Error_Key The failure reported.
   --  @param Directory The directory the result names.
   --  @param Wrote_Some Whether earlier items of the batch were written.
   --  @return The failed result.
   function Batch_Failed
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Error_Key  : String;
      Directory  : String;
      Wrote_Some : Boolean)
      return Operation_Result;

   --  Finalize an operation error before scheduling its reload: the error
   --  is what the operation reports, whatever the reload does.
   --  @param Model Window whose error and listing to update.
   --  @param Settings Directory settings for the reload.
   --  @param Error_Key Operation error to preserve through completion.
   --  @param Path The path the error's message names, or "" when none.
   --  @param Notice_Key A second message said beside the error
   --    (Files.Model.Set_Error_Notice), or "".
   procedure Reload_With_Error
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Error_Key : String;
      Path : String := "";
      Notice_Key : String := "");

   --  Read the view again after an operation that says Error_Key ("" when
   --  it has nothing to say), selecting Select_Path, else Select_Name. It
   --  is said before the reload is scheduled: a read in the background
   --  keeps it and, with nothing said, shows the view's own line when it
   --  lands (search results their notice) -- and the error line moving
   --  after the read began would make the read stale, so a search would
   --  run twice. A reload done here shows the view's own line too, so what
   --  the operation says is said again after it.
   --
   --  @param Model Window whose error and listing to update.
   --  @param Settings Directory settings for the reload.
   --  @param Error_Key What the operation says, or "".
   --  @param Path The path the error's message names, or "" when none.
   --  @param Select_Name Leaf name to select after the reload.
   --  @param Select_Path Full path to select after the reload.
   --  @param Notice_Key A second message said beside Error_Key, or "".
   --  @param Preserve_Selection Keep the selected paths when nothing is
   --    named to select (Reload_Current_Directory's).
   --  @return The reload's result.
   function Reload_Saying
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Error_Key   : String;
      Path        : String := "";
      Select_Name : String := "";
      Select_Path : String := "";
      Notice_Key  : String := "";
      Preserve_Selection : Boolean := False)
      return Operation_Result;

   --  How an operation that went through ends: the view read again
   --  (Reload_Saying, saying Error_Key and selecting Select_Path, else
   --  Select_Name), and the operation's success naming Result_Path -- or,
   --  where the reload itself failed, the reload's result.
   --
   --  @param Model Window whose error and listing to update.
   --  @param Settings Directory settings for the reload.
   --  @param Result_Path The path the success names.
   --  @param Error_Key What the operation says, or "".
   --  @param Select_Name Leaf name to select after the reload.
   --  @param Select_Path Full path to select after the reload.
   --  @return Success naming Result_Path, or the reload's failure.
   function Reload_Then_Succeed
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Result_Path : String;
      Error_Key   : String := "";
      Select_Name : String := "";
      Select_Path : String := "")
      return Operation_Result;

   --  The one way a view moves to a folder: Path read (Load_Folder); a read
   --  that fails says why in the error line (unless Say_Failure is False:
   --  a window not yet started has none) and leaves the window as it was;
   --  one that works is installed by Install -- navigated to, the typed
   --  path committed, a step back or forward, a window started -- and
   --  shown (Show_Loaded_Folder).
   --
   --  @param Model Window that moves.
   --  @param Settings Settings to list with.
   --  @param Path The folder to read.
   --  @param Install Puts Load's items in the window as the move does.
   --  @param Load (Install's) The listing read, to install.
   --  @param Say_Failure Set the error line when the read fails.
   --  @return Navigated, with the folder read; or Failed, with the read's
   --    error key and Path.
   function Load_And_Show
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Path        : String;
      Install     : not null access procedure
        (Model : in out Files.Model.Window_Model;
         Load  : Files.File_System.Directory_Load_Result);
      Say_Failure : Boolean := True)
      return Operation_Result;

   --  Put a staged file or folder at Target, as Files.File_System.Transfer.Publish_Staged
   --  does: never over an entry already there, flushed before and named
   --  after, intended and recorded as created. The one way Compress and
   --  Extract publish what they made.
   --
   --  @param Staged The finished file or folder inside a stage.
   --  @param Target Where it is published.
   --  @param Identity Set to its identity token, for its Undo.
   --  @param Revision Set to its tree revision, for its Undo.
   --  @return False when it was not published; Staged is then left for the
   --    caller to discard with its stage.
   function Publish_Staged
     (Staged   : String;
      Target   : String;
      Identity : out Ada.Strings.Unbounded.Unbounded_String;
      Revision : out Ada.Strings.Unbounded.Unbounded_String)
      return Boolean;

   --  Remove an operation's private stage (Files.Jobs.Context.Discard_Stage);
   --  a removal that fails is traced with its path, and leaves the stage
   --  for the job scavenger.
   --  @param Stage The stage directory.
   procedure Discard_Stage (Stage : String);

   --  @param Path Entry to test.
   --  @return True when Path is inside a trash's files folder.
   function Is_Trash_Child (Path : String) return Boolean;

   --  Make Dest from Source as Kind says -- a copy of the whole tree, a
   --  symbolic link or a hard link to it -- and say what was made by the one
   --  rule Undo recognises it by: its identity, and its tree revision (none
   --  for a symbolic link; a hard link's taken after linking, which the
   --  stable revision does not tell from its source's). Duplicate, Create
   --  Links and Redo all make an entry through it.
   --
   --  @param Kind What to make; Create_None makes nothing and fails.
   --  @param Source The entry made from.
   --  @param Dest Where it is made; nothing may be there.
   --  @param Batch The copy batch a copy belongs to.
   --  @param Identity The made entry's identity token, "" when it failed.
   --  @param Revision Its tree revision as Undo checks it.
   --  @return Whether it was made, and why not.
   function Create_Entry
     (Kind               : Files.Undo.History.Undo_Create_Kind;
      Source, Dest       : String;
      Batch              : Files.Jobs.Copy_Context.Session;
      Identity, Revision : out Files.Types.UString)
      return Files.File_System.Mutation_Result;

end Files.Operations.Support;

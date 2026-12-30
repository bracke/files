with Files_Suite.Support.Guards;
with Files.Operation_Results;
with Files.Desktop_Applications;
with Files.Model;
with Files.Settings;
with Files.Types;
with Files.UI_Types;

--  Helpers shared by the operation test sections (Files_Suite.Operations,
--  Transfer, Recovery, History, Trash, Search, Thumbnails, Archives, Info,
--  Names, Refresh and Open_Actions): fixtures, waits on background work, and
--  the names no host accepts.
package Files_Suite.Operations_Support is

   --  Path's permission bits, asserting the host reports them.
   --
   --  @param Path Entry whose mode to read.
   --  @param With_Special_Bits Keep the setuid, setgid and sticky bits.
   --  @return The owner, group and other bits of Path (below 8#1000#), and
   --  the special bits above them when With_Special_Bits.
   function Mode_Of (Path : String; With_Special_Bits : Boolean := False) return Natural;

   --  The result of an operation once it is finished: a helper or paste
   --  execution it left running is driven to its end first. With
   --  background transfers on, as the window always has them, a start that
   --  succeeded must have left a helper running: one that ran on the
   --  window's thread fails the test unless the caller says the operation
   --  runs there (a rename) or may finish within its start (a paste or
   --  drop whose helper ended in its first step, one whose every item was
   --  skipped).
   --
   --  @param Model Window model the operation ran in.
   --  @param Settings Settings the operation runs with.
   --  @param Started The result the operation returned when it was started.
   --  @param Expect_Helper Whether the operation runs as the window runs it:
   --    background transfers on, and a successful start leaving a helper
   --    running. False only for a test of the in-window path, or an
   --    operation the window too runs in place (a rename, a skipped paste).
   --  @return Started, or the result of the finished execution.
   function Complete_Operation
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Started       : Files.Operation_Results.Operation_Result;
      Expect_Helper : Boolean := True) return Files.Operation_Results.Operation_Result;

   --  Run the window's foreground job to its end the way a frame does
   --  (Controller.Advance_Foreground_Job: the job's step, then the path
   --  moves it made followed in the settings), asserting it ends.
   --
   --  @param Model Window model whose job to run.
   --  @param Settings Settings the moves are followed in.
   procedure Finish_In_Window
     (Model : in out Files.Model.Window_Model; Settings : in out Files.Settings.Settings_Model);

   --  Bring the selected item's details in the way a window does, off the
   --  UI thread: asked of the reader and polled until read.
   --
   --  @param Model Window model whose selected item to read.
   procedure Await_Item_Details (Model : in out Files.Model.Window_Model);

   --  Make Directory read-only and say whether that refuses a new entry: as
   --  POSIX root a create still succeeds and a refused write has nothing to
   --  observe. On Windows the mode is a protected DACL, which binds an
   --  elevated process too, so being elevated is no reason to give up there.
   --
   --  @param Directory Existing directory to lock.
   --  @return True when a file can no longer be created in Directory.
   function Lock_Directory (Directory : String) return Boolean;

   --  Give Directory its owner's write access back.
   --
   --  @param Directory Directory Lock_Directory locked.
   procedure Unlock_Directory (Directory : String);

   --  Saves XDG_DATA_HOME, HOME and FILES_TRASH_BACKEND, resets Root and the
   --  XDG trash fixture, runs Check, removes the trash fixtures, and restores
   --  the environment (also when Check raises).
   --
   --  @param Check The checks to run in the trash environment.
   procedure With_Trash_Environment (Check : not null access procedure);

   --  Info-pane detail text as the renderer composes it: Key's pattern with
   --  {Name} filled in.
   --
   --  @param Key Catalog key of the detail's pattern.
   --  @param Name Placeholder name in the pattern.
   --  @param Value Text the placeholder is filled with.
   --  @return The composed detail text.
   function Detail_Value (Key : String; Name : String; Value : String) return String;

   --  Detail_Value with the value itself looked up in the localization
   --  catalog.
   --
   --  @param Key Catalog key of the detail's pattern.
   --  @param Name Placeholder name in the pattern.
   --  @param Value_Key Catalog key of the value filled in.
   --  @return The composed detail text.
   function Detail_Localized_Value (Key : String; Name : String; Value_Key : String) return String;

   --  A line-count detail followed by the localized encoding detail.
   --
   --  @param Key Catalog key of the line-count pattern.
   --  @param Lines The line count, as text.
   --  @param Encoding_Key Catalog key of the encoding's name.
   --  @return The composed detail text.
   function Detail_Lines_Encoding (Key : String; Lines : String; Encoding_Key : String) return String;

   --  Write the info-pane metadata fixtures (text, source, office, PDF, PNG,
   --  JPEG) into Root.
   procedure Write_Info_Metadata_Fixtures;

   --  Saves the XDG and locale variables, resets Root, writes the
   --  desktop-entry fixture under it, points the XDG/locale variables at it,
   --  runs Check, and restores the environment (also when Check raises).
   --
   --  @param Check The checks to run against the fixture.
   procedure With_Desktop_Application_Fixture (Check : not null access procedure);

   --  The application named Name, or one with every field empty.
   --
   --  @param Apps Discovered applications.
   --  @param Name Name of the application to find.
   --  @return The application named Name, or an empty one.
   function Find_Application
     (Apps : Files.Desktop_Applications.Application_Vectors.Vector;
      Name : String)
      return Files.Desktop_Applications.Application;

   --  Runs this executable's abandon-transport crash fixture, which reports
   --  the transport it left behind in the file Report; Path receives that
   --  pathname.
   --
   --  @param Report File the fixture reports its transport in.
   --  @param Path The abandoned transport's pathname.
   procedure Create_Abandoned_Transport (Report : String; Path : out Files.Types.UString);

   --  Point the temporary directory (TMPDIR, TMP and TEMP, so every host
   --  and the helpers it starts agree) at a fresh private folder under the
   --  test root, until Environment ends. A recovery scan looks at every job
   --  folder in the temporary directory: in a private one it sees only the
   --  test's own, not one another test or process is still making or
   --  clearing away, which would make it answer "retry later".
   --
   --  @param Environment Guard that restores the variables.
   procedure Use_Private_Temp (Environment : in out Files_Suite.Support.Guards.Environment_Guard);

   --  A name with a NUL in it, which no host accepts; shared, like the
   --  names after it, by the create and rename checks.
   --
   --  @return The name.
   function Nul_Name return String;

   --  A name with a tab in it, which no host accepts.
   --
   --  @return The name.
   function Tab_Name return String;

   --  A name with a raw C1 control byte in it, which no host accepts.
   --
   --  @return The name.
   function C1_Name return String;

   --  A name with a UTF-8 encoded C1 control in it, which no host accepts.
   --
   --  @return The name.
   function Encoded_C1_Name return String;

   --  A name with a truncated UTF-8 sequence in it, which no host accepts.
   --
   --  @return The name.
   function Truncated_UTF8_Name return String;

   --  A name with an overlong UTF-8 sequence in it, which no host accepts.
   --
   --  @return The name.
   function Overlong_UTF8_Name return String;

   --  A no-break space, as the text field enters it.
   --
   --  @return The UTF-8 bytes of U+00A0.
   function NBSP_Name return String;

   --  An ideographic space, as the text field enters it.
   --
   --  @return The UTF-8 bytes of U+3000.
   function Ideographic_Space_Name return String;

   --  A name ending in a no-break space.
   --
   --  @return The name.
   function Trailing_NBSP_Name return String;

   --  A name ending in an ideographic space.
   --
   --  @return The name.
   function Trailing_Ideographic_Name return String;

   --  Whether a background read of Model's view is in flight.
   --
   --  @param Model Window model to ask.
   --  @return True while its background read runs.
   function Background_Read (Model : Files.Model.Window_Model) return Boolean;

   --  Collect the model's background read, if one is in flight, the way the
   --  window does, asserting it completes and lands: one Advance drops
   --  unshown (found stale and owed again) fails. With none in flight (an
   --  operation that read the view itself, or a helper whose own listing
   --  was shown) it does nothing: where what follows depends on a read,
   --  use Await_Scheduled_Read.
   --
   --  @param Model Window model whose read to collect.
   --  @param Settings Settings the read applies with.
   --  @param Applied Whether the read replaced the listing.
   procedure Await_View
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Applied  : out Boolean);

   --  Await_View for a read the caller's next checks depend on: asserts
   --  the operation scheduled one.
   --
   --  @param Model Window model whose read to collect.
   --  @param Settings Settings the read applies with.
   --  @param What What the read follows, for the assertion's message.
   procedure Await_Scheduled_Read
     (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model; What : String);

   --  Await_View for a read that must replace the listing (a search again,
   --  a changed folder): asserts it did.
   --
   --  @param Model Window model whose read to collect.
   --  @param Settings Settings the read applies with.
   --  @param What What the read is, for the assertion's message.
   procedure Await_Replaced
     (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model; What : String);

   --  Await_View, when whether the read replaced the listing does not matter.
   --
   --  @param Model Window model whose read to collect.
   --  @param Settings Settings the read applies with.
   procedure Await_View (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model);

   --  Wait for the model's background read to finish its snapshot (not yet
   --  applied), asserting it was not cancelled.
   --
   --  @param Model Window model whose read to wait for.
   --  @param What What the assertion reports.
   procedure Await_Refresh_Ready (Model : Files.Model.Window_Model; What : String);

   --  Collect the model's background read the way the window does, asserting
   --  it ended and whether it replaced the listing.
   --
   --  @param Model Window model whose read to collect.
   --  @param Settings Settings the read applies with.
   --  @param Expected Whether the read should replace the listing.
   --  @param What What the assertions report.
   procedure Await_Refresh_Applied
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Expected : Boolean;
      What     : String);

   --  Whether only Path's owner can reach it.
   --
   --  @param Path Entry to check.
   --  @return True when nobody but the owner has access to Path.
   function Is_Owner_Only (Path : String) return Boolean;

   --  Confirm the destination picker through the real interaction reducer.
   --
   --  @param Model Window model whose picker to confirm.
   --  @param Settings Settings the reducer runs with.
   procedure Confirm_Pick
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model);

   --  Drive a background operation to completion the way the UI does:
   --  its progress overlay is open, and it is collected without blocking.
   --
   --  @param Model Window model the operation runs in.
   --  @param Settings Settings the operation runs with.
   --  @param Step The operation's result, replaced by the finished one.
   procedure Finish_Background_Operation
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Step     : in out Files.Operation_Results.Operation_Result);

   --  Advance the search going on in Model, as the window's poll does, until
   --  it ends, and assert that it did.
   --
   --  @param Model Window model searching.
   --  @param Settings Settings the search was started with.
   --  @return Success with the notice it ended with, or a failure when it
   --    did not look everywhere because it failed or was stopped.
   function Finish_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Files.Operation_Results.Operation_Result;

   --  Search the folder Model shows for Query, by Scope, as a window does:
   --  through its helper, run to its end and its results shown, asserting
   --  the search ran and they are.
   --
   --  @param Model Window model, working in the background, to search in.
   --  @param Settings Settings the search runs with.
   --  @param Query What to search for.
   --  @param Scope By name or by content.
   procedure Search_In_Background
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Query    : String;
      Scope    : Files.UI_Types.Tree_Search_Scope := Files.UI_Types.Search_Names);

end Files_Suite.Operations_Support;

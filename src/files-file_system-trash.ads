with Ada.Calendar;

--  The system trash: moving entries there, what is in it, and putting
--  them back. Clients with this, not the whole of Files.File_System.
package Files.File_System.Trash is

   type Trash_Backend is
     (Trash_Unavailable,
      Trash_Windows_Recycle_Bin,
      Trash_Macos_Native,
      Trash_Xdg_Data_Home,
      Trash_Home_Data,
      Trash_Macos_Home);

   --  Return whether a platform trash backend is available in the current environment.
   --
   --  @return True when Move_To_Trash can use a configured trash location.
   function Trash_Is_Available return Boolean;

   --  Validate whether an entry can be moved to the selected trash backend.
   --
   --  This performs non-mutating checks used before multi-item delete so later
   --  failures do not move earlier selected files.
   --
   --  @param Path Entry to preflight for trash movement.
   --  @return Success when Move_To_Trash can be attempted safely.
   function Move_To_Trash_Preflight
     (Path : String)
      return Mutation_Result;

   --  Return the directory that holds trashed payloads for the current backend.
   --
   --  This is <Trash_Base_Path>/files for the freedesktop XDG and home-data
   --  backends, and <Trash_Base_Path> itself for the macOS flat home backend.
   --
   --  @return Trashed-payload directory, or an empty string when unavailable.
   function Trash_Files_Directory return String;

   --  Return whether Path identifies the active trash payload directory.
   --  Filesystem identity is used when possible so aliases such as symbolic
   --  links cannot bypass trash-view safety rules.
   --
   --  @param Path Existing directory path to compare with the trash payload.
   --  @return True only when Path identifies the active payload directory.
   function Is_Trash_Files_Directory (Path : String) return Boolean;

   --  Whether Path is an item in a volume's own trash, which the trash view
   --  lists beside the home trash's items.
   --
   --  @param Path Entry to test.
   --  @return True when Path is directly in a valid volume trash's files/.
   function Is_Volume_Trash_Item (Path : String) return Boolean;

   --  Capture a payload's original path before recording restore history.
   --  @param Trashed_Path Trash or replacement recovery payload pathname.
   --  @return Original path from its sidecar, or empty on failure.
   function Trash_Original_Path (Trashed_Path : String) return String;

   --  Restore a trashed payload to its recorded original location.
   --
   --  For freedesktop backends the original path is read from the matching
   --  <base>/info/<name>.trashinfo sidecar, URL-decoded, and the payload is
   --  moved back; the sidecar is removed on success. Backends without a sidecar
   --  fail with error.trash.restore_unavailable.
   --
   --  @param Trashed_Path Payload path inside the trash files directory.
   --  @param Expected_Identity Optional history snapshot verified before restoring the payload.
   --  @param Expected_Original Authoritative restore destination captured in history.
   --  @return Mutation result with a localized error key on failure.
   function Restore_From_Trash
     (Trashed_Path : String; Expected_Identity : String := ""; Expected_Original : String := "")
      return Mutation_Result;

   --  As Move_To_Trash, but also report the payload's path inside the trash so
   --  callers can later restore it (used by Undo).
   --
   --  @param Path Entry to move to trash.
   --  @param Trashed_Path Set to the payload's location in the trash on success.
   --  @param Recorded_Path Where the trash says the item came from, so a
   --    restore puts it back there; empty means Path. A recovery payload
   --    names its original location this way, not its hidden stage.
   --  @return Mutation result with a localized error key on failure.
   function Move_To_Trash
     (Path          : String;
      Trashed_Path  : out Files.Types.UString;
      Recorded_Path : String := "")
      return Mutation_Result;

   --  Permanently delete a single trashed or application recovery payload and
   --  its metadata.
   --
   --  Removes the payload through Delete_Permanently and, for freedesktop
   --  backends, best-effort removes the matching <base>/info/<name>.trashinfo
   --  sidecar so the trash entry leaves no orphaned metadata behind. Sidecar
   --  removal never fails the operation; the payload deletion result is
   --  returned.
   --
   --  @param Trashed_Path Payload path inside the trash files directory.
   --  @return Mutation result with a localized error key on failure.
   function Delete_Trashed_Item
     (Trashed_Path : String)
      return Mutation_Result;

   --  Remove the freedesktop trashes' info files whose item is surely gone
   --  (a refused lookup is not gone) and that are older than a trash in
   --  progress can be: a crash between writing one and moving its item in
   --  leaves one describing nothing, which keeps its name taken. Nothing on
   --  hosts whose trash keeps no info files. Best effort: what cannot be
   --  judged or removed stays.
   procedure Remove_Orphan_Info_Files;

   --  Delete for good what went into the freedesktop trashes, the home one
   --  and the volumes', more than Days days ago, by the date its info file
   --  says. One whose date cannot be read stays, as everything does on hosts
   --  whose trash keeps no info files. Nothing but the trash is touched, so
   --  it may run beside the window.
   --
   --  @param Days How many days an item stays.
   --  @return The items deleted, by their paths in the trash.
   function Delete_Older_Than (Days : Positive) return Files.Types.String_Vectors.Vector;

   --  Return the trash backend selected for the current environment.
   --
   --  @return Backend that Move_To_Trash will use, or Trash_Unavailable.
   function Trash_Backend_Of_Current_Environment return Trash_Backend;

   --  The folders the trash view lists besides the home trash's own: the
   --  items folder of every existing volume trash of this user (on the
   --  mounts the root list shows, and those trashed into before).
   --
   --  @return Items folders, unvalidated beyond being trash bases.
   function Volume_Trash_Item_Directories return Files.Types.String_Vectors.Vector;

private

   --  A request for the host's own trash: the backend, the entry, and
   --  whether it needs the host's API or can be done in this process.
   type Native_Trash_Request is record
      Backend                 : Trash_Backend := Trash_Unavailable;
      Path                    : UString;
      Requires_Native_Api     : Boolean := False;
      Can_Use_Current_Process : Boolean := False;
   end record;

   --  What became of a request for the trash. Supported: this host has that
   --  trash here. Attempted: the move was tried (False when unsupported, so a
   --  refusal is told apart from an absent trash). Error_Key: why it did not
   --  complete.
   type Native_Trash_Result is record
      Supported : Boolean := False;
      Attempted : Boolean := False;
      Completed : Boolean := False;
      Error_Key : UString;
   end record;

   --  Move an entry to trash when a supported trash backend is available.
   --
   --  @param Path Entry to move to trash.
   --  @return Mutation result with a localized error key on failure.
   function Move_To_Trash
     (Path : String)
      return Mutation_Result;

   --  Evaluate native trash support for Request without deleting anything.
   --
   --  @param Request Native trash request metadata.
   --  @return Native trash support result.
   function Evaluate_Native_Trash
     (Request : Native_Trash_Request)
      return Native_Trash_Result;

   --  Format a timestamp for freedesktop trashinfo DeletionDate metadata.
   --
   --  @param Value Time value to format.
   --  @return Local timestamp in YYYY-MM-DDTHH:MM:SS form.
   function Trash_Deletion_Date
     (Value : Ada.Calendar.Time)
      return String;

   --  Set only by the test suite (Files.File_System.Trash.Testing.Refuse_Native_Trash):
   --  the desktop's own trash then refuses every item, as an unreachable
   --  Recycle Bin would, so the refusal paths can be exercised where the
   --  trash is reachable. The application never sets it.
   Native_Trash_Refused : Boolean := False
     with Atomic;

   --  Set only by the test suite (Files.File_System.Trash.Testing.Withhold_Trash_Location):
   --  a trash that takes an item then reports no place for it, as the
   --  Finder may, so the Undo that cannot follow it is exercised on every
   --  host. The application never sets it.
   Trash_Location_Withheld : Boolean := False
     with Atomic;

   --  Set only by the test suite (Files.File_System.Trash.Testing.Change_Trashed_After_Copy):
   --  called with the trashed item a restore from a trash on another device
   --  has just copied back, before it removes that item, so the suite can put
   --  another item under its name as emptying the trash and trashing again
   --  would. The application never sets it.
   After_Restore_Copy : Copy_Hook := null
     with Atomic;

end Files.File_System.Trash;

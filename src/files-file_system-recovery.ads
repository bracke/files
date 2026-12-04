--  The crash-safe replace: an entry preserved aside in a private stage
--  beside it (registered so a crash is finished later), put back, released
--  to the trash or discarded. The move every mover makes, with its
--  cross-device copy, is the child Recovery.Moves.
private package Files.File_System.Recovery is
   --  @param Path Original destination to preserve.
   --  @param Backup Recoverable payload path. On failure it is empty -- the
   --    original is back at Path -- unless the original moved into the stage
   --    and could not be moved back; it then names where the original is.
   --  @return Result of preserving the original.
   function Preserve (Path : String; Backup : out Files.Types.UString) return Mutation_Result;

   --  @param Path Possible recovery payload.
   --  @return True when Path identifies an application replacement backup.
   function Recognizes (Path : String) return Boolean;

   --  Permanently remove a recognized recovery payload and its sidecars.
   --  @param Path Recovery payload to discard.
   --  @return Mutation result with a localized error key on failure.
   function Discard (Path : String) return Mutation_Result;

   --  Take a payload out of its stage on purpose -- moved to where it goes,
   --  or removed -- so that a stop part way leaves a stage Sweep_Registry
   --  finishes rather than keeps for good. The stage is marked, durable and
   --  held, before Leave runs; once the payload has left, the stage and its
   --  record go. A payload that did not leave keeps its stage, record and
   --  all, and the marker goes with it whole again.
   --  @param Path Payload returned by Preserve.
   --  @param Leave Moves or removes the payload; True when it has left.
   --  @param Ran Whether Leave was called: False when another operation
   --    holds the stage or it could not be marked, the payload untouched.
   --  @return True when the payload left.
   function Vacate
     (Path  : String;
      Leave : not null access function return Boolean;
      Ran   : out Boolean)
      return Boolean;

   --  @param Path Payload returned by Preserve.
   --  @return Original path from the recovery sidecar, or empty on failure.
   function Original_Path (Path : String) return String;

   --  Return every still-valid recovery payload recorded for this user. A
   --  pure query: nothing is removed, resumed or finished (Sweep_Registry
   --  does that).
   --  @return Valid registered payload paths; stale records are omitted.
   function Registered_Payloads return Files.Types.String_Vectors.Vector;

   --  Finish what the registry shows was interrupted: drop records whose
   --  stage is gone and duplicate records, move a stopped release's payload
   --  back, and remove a stage whose payload a restore or release moved out
   --  (it carries their marker). A registered stage with no payload and no
   --  marker is left alone while Preserve may still be filling it, perhaps
   --  in another process -- for Unfilled_Stage_Grace after it was made; one
   --  older than that was abandoned by a Preserve that stopped, and goes.
   procedure Sweep_Registry;

   --  How long after its stage was made a Preserve may still be filling it.
   --  Preserve moves the original in by a rename beside it, a moment's work;
   --  an hour leaves room for a stalled disk without keeping an abandoned
   --  stage for good.
   Unfilled_Stage_Grace : constant Duration := 3_600.0;

   --  @param Path Payload returned by Preserve.
   --  @param Expected_Identity Optional history snapshot verified before restoration.
   --  @param Expected_Original Destination captured when history was recorded.
   --  @return Result of restoring to its recorded original location.
   function Restore
     (Path : String; Expected_Identity : String := ""; Expected_Original : String := "") return Mutation_Result;

   --  Hand a payload nothing will restore any more (its history is ending)
   --  to the system trash under its original name, and remove its stage, so
   --  a replaced original is neither lost nor left hidden beside its folder.
   --  @param Path Payload returned by Preserve.
   --  @param To_Trash Moves an entry (Path) to the system trash, recording
   --    Original as where it came from.
   --  @return Success when the payload is in the trash and its stage gone;
   --    on failure the payload is left where it was.
   function Release
     (Path     : String;
      To_Trash : not null access function (Path, Original : String) return Mutation_Result)
      return Mutation_Result;

private

   --  A test hook: called with Acquired False when a registry change finds
   --  the registry's lock held by another and is about to wait for it, and
   --  with Acquired True when that wait then took the lock.
   type Registry_Wait_Hook is access procedure (Acquired : Boolean);

   --  Set (null clears) the procedure a registry change calls when it finds
   --  the lock held and is about to wait, and once it took it (test hook).
   --
   --  @param Hook Procedure to call, or null.
   procedure Set_Registry_Wait_Hook (Hook : Registry_Wait_Hook);

   --  Drop the registry record for a payload whose stage was removed by a
   --  caller other than Discard or Restore (which unregister themselves).
   --  @param Payload Payload path returned by Preserve.
   procedure Unregister (Payload : String);

end Files.File_System.Recovery;

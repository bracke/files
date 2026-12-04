--  The move every mover makes (rename, trash, drop import, restore from
--  the trash): a no-replace rename, and where the rename cannot cross a
--  device, a copy and the removal of the source -- set aside first through
--  Recovery.Preserve, so a source that changed meanwhile is never lost.
with Files.Jobs.Copy_Context;
package Files.File_System.Recovery.Moves is

   --  What Move_By_Copy does with a published copy when the source cannot
   --  then be removed (it changed, it is not the item copied, or a sync or
   --  removal failed). A move takes the copy back, so the source stays the
   --  one item. A restore from the trash keeps it: the item is back, and the
   --  source stays in the trash, still listed there with its info file.
   type Unremoved_Source_Rule is (Take_Copy_Back, Keep_Both);

   --  How Move_Or_Copy moved an entry, or why it did not.
   --  Renamed: one no-replace rename moved it. Copied: the rename could not
   --  cross a device boundary (or the filesystem has no no-replace rename),
   --  so Move_By_Copy ran and its result is returned. Refused: the rename
   --  was refused for a reason a copy would meet too (permission, a busy or
   --  vanished source, an occupied target), so nothing was copied.
   type Move_Route is (Renamed, Copied, Refused);

   --  The move every mover makes: a no-replace rename, and only where the
   --  rename cannot go (Copy_May_Replace_Move), the copy and delete of
   --  Move_By_Copy. A rename that raises counts as refused.
   --  @param Source Entry to move.
   --  @param Destination New pathname; never replaced.
   --  @param Fallback_Key Error key for a failure with no more specific cause.
   --  @param Route Which way it went (see Move_Route).
   --  @param Identity The copy's identity when Route is Copied; else empty.
   --  @param Revision The copy's tree revision when Route is Copied; else empty.
   --  @param Copy_Kept Move_By_Copy's Copy_Kept when Route is Copied; else False.
   --  @param Cancel What stops the copy: the job's cancellation unless given another,
   --    null for none (Move_By_Copy's).
   --  @param Batch Shared hard-link journal of a multi-item job (Move_By_Copy's).
   --  @param If_Source_Stays What becomes of the copy when Source cannot be removed
   --    (Move_By_Copy's).
   --  @param After_Copy Called with Source once the copy is published (Move_By_Copy's).
   --  @param Expected_Identity The identity Source must have when it is
   --    snapshotted for the copy, or "" for no check (Move_By_Copy's).
   --  @return Success when Destination holds the item and Source is gone.
   function Move_Or_Copy
     (Source, Destination : String;
      Fallback_Key        : String;
      Route               : out Move_Route;
      Identity, Revision  : out Files.Types.UString;
      Copy_Kept           : out Boolean;
      Cancel              : Cancellation_Check := Job_Cancelled;
      Batch               : Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Empty_Session;
      If_Source_Stays     : Unremoved_Source_Rule := Take_Copy_Back;
      After_Copy          : Copy_Hook := null;
      Expected_Identity   : String := "")
      return Mutation_Result;

private

   --  The cross-device half of a move, where rename cannot go: copy Source
   --  to the new path Destination, then remove Source. Rename, trash, drop
   --  import and restore-from-trash all fall back to this.
   --  @param Source Entry to move.
   --  @param Destination New pathname; never replaced.
   --  @param Fallback_Key Error key for a failure with no more specific cause.
   --  @param Identity The copy's identity, empty if no copy was published.
   --  @param Revision The copy's tree revision.
   --  @param Copy_Kept Set when, after a failure, the copy is still at
   --    Destination: its removal was refused, the source was set aside, or
   --    If_Source_Stays is Keep_Both.
   --  @param Cancel What stops it: the job's cancellation unless given another, null for none.
   --  @param Batch Shared hard-link journal of a multi-item job.
   --  @param If_Source_Stays What becomes of the copy when Source cannot be removed.
   --  @param After_Copy Called with Source once the copy is published,
   --    before Source is checked and removed; null for none.
   --  @param Expected_Identity The identity Source must have when it is
   --    snapshotted for the copy, or "" for no check: another entry under
   --    its name is then refused with Fallback_Key, nothing copied. The
   --    snapshot is what the removal checks Source against afterwards, so
   --    only the entry named is ever copied and removed.
   --  @return Success when Destination holds the item and Source is gone;
   --    otherwise Source is where it was (unless set aside, see Copy_Kept).
   function Move_By_Copy
     (Source, Destination : String;
      Fallback_Key        : String;
      Identity, Revision  : out Files.Types.UString;
      Copy_Kept           : out Boolean;
      Cancel              : Cancellation_Check := Job_Cancelled;
      Batch               : Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Empty_Session;
      If_Source_Stays     : Unremoved_Source_Rule := Take_Copy_Back;
      After_Copy          : Copy_Hook := null;
      Expected_Identity   : String := "")
      return Mutation_Result;

end Files.File_System.Recovery.Moves;

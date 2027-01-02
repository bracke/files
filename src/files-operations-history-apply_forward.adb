separate (Files.Operations.History)
--  Apply the forward (redo) direction of Action. Returns True on full
--  success. Undo_Restore_Trash is undo-only and never reaches here.
function Apply_Forward
  (Action : in out Files.Undo.History.Undo_Entry; Model : in out Files.Model.Window_Model)
   return Boolean
is
   Succeeded : Boolean := True;
   Copy_Batch : Files.Jobs.Copy_Context.Session;
   Forwarded  : Path_Sets.Set := To_Set (Action.Forward_Completed);
begin
   if Action.Kind = Files.Undo.History.Undo_Delete_Created and then Action.Create_Kind = Files.Undo.History.Create_Copy
     and then Natural (Action.Items.Length) > 1
   then
      Copy_Batch := Files.Jobs.Copy_Context.Create;
      Files.Jobs.Copy_Context.Save (Copy_Batch, Action.Copy_Records);
   end if;
   case Action.Kind is
      when Files.Undo.History.Undo_Rename | Files.Undo.History.Undo_Move =>
         --  Re-run the original transition: from the reverted (To) location
         --  back to the post-operation (From) location.
         Succeeded := Move_Back (Action, Model, Files.Undo.History.Redo_Side);

      when Files.Undo.History.Undo_Delete_Created =>
         --  Re-create each destination from its recorded source, retaining
         --  successful publications across retries of a partial Redo.
         for Index in Action.Items.First_Index .. Action.Items.Last_Index loop
            if Files.Jobs.Context.Cancelled then
               return False;
            end if;
            declare
               Dest   : constant String := To_String (Action.Items (Index).From);
               Source : constant String := To_String (Action.Items (Index).Forward);
               Marked : constant Boolean :=
                 Forwarded.Contains (To_String (Action.Items (Index).From));
               Matches : constant Boolean :=
                 Completed_Creation_Matches (Action, Index, Dest);
            begin
               if Matches then
                  --  A helper may have published the entry before its
                  --  completion marker reached the history journal.
                  if not Marked then
                     Action.Forward_Completed.Append (Action.Items (Index).From);
                     Forwarded.Include (To_String (Action.Items (Index).From));
                     --  Recognised again by a retry (Completed_Creation_Matches).
                     Files.Undo.Journal.Checkpoint
                       (Files.Model.History.State (Model), Action, Files.Undo.History.Redo_Side,
                        Timing => Files.Undo.Journal.Within_Second);
                  end if;
               else
                  if Marked then
                     --  Persist the invalidation before attempting to
                     --  recreate a missing publication. A crash must not
                     --  revive a marker that no longer describes Path.
                     Remove_Completion (Action, Action.Items (Index).From, Files.Undo.History.Redo_Side);
                     Forwarded.Exclude (To_String (Action.Items (Index).From));
                     Files.Undo.Journal.Checkpoint
                       (Files.Model.History.State (Model), Action, Files.Undo.History.Redo_Side);
                  end if;
                  --  A source gone for sure, or a destination that may be
                  --  taken (a refused lookup is not a free one), fails it.
                  if Source = "" or else Files.IO.Fs_Primitives.Entry_Is_Absent (Source)
                    or else not Files.IO.Fs_Primitives.Entry_Is_Absent (Dest)
                  then
                     Succeeded := False;
                  else
                     declare
                        Identity, Revision : Files.Types.UString;
                        --  A hard link is made again only to a source whose
                        --  revision can be read (or a link, which has none):
                        --  one that cannot be verified is not linked blind.
                        Verifiable : constant Boolean :=
                          Action.Create_Kind /= Files.Undo.History.Create_Hard_Link
                          or else Hostkit.Fs.Is_Link (Source)
                          or else Hard_Link_Snapshot (Source) /= "";
                        Created : constant Boolean :=
                          Verifiable
                          and then Create_Entry (Action.Create_Kind, Source, Dest, Copy_Batch, Identity, Revision)
                            .Success;
                     begin
                        if Created then
                           Action.Items (Index).Identity := Identity;
                           Action.Items (Index).Tree_Revision := Revision;
                           Action.Forward_Completed.Append (Action.Items (Index).From);
                           Forwarded.Include (To_String (Action.Items (Index).From));
                           Action.Copy_Records := Files.Jobs.Copy_Context.Records (Copy_Batch);
                           --  Written now: only the journal knows this entry's
                           --  identity, which is what tells a retry it is ours.
                           Files.Undo.Journal.Checkpoint
                             (Files.Model.History.State (Model), Action, Files.Undo.History.Redo_Side);
                        else
                           Succeeded := False;
                        end if;
                     end;
                  end if;
               end if;
            end;
         end loop;

      when Files.Undo.History.Undo_Set_Permissions | Files.Undo.History.Undo_Set_Ownership
            | Files.Undo.History.Undo_Set_Times =>
         --  Re-apply the mode or owner the change set (Forward).
         case Replay_Metadata (Action, After_Change) is
            when Stopped     => return False;
            when Item_Failed => Succeeded := False;
            when Replayed    => null;
         end case;

      when Files.Undo.History.Undo_Turn_Picture =>
         case Turn_Pictures (Action, Model, Files.Undo.History.Redo_Side) is
            when Stopped     => return False;
            when Item_Failed => Succeeded := False;
            when Replayed    => null;
         end case;

      when Files.Undo.History.Undo_Restore_Trash | Files.Undo.History.Undo_None =>
         Succeeded := False;
   end case;
   return Succeeded;
end Apply_Forward;

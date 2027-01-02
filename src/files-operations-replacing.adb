with Ada.Strings.Unbounded;
with Files.File_Identities;
with Files.File_System.Recovery_Registry;
with Files.File_System.Transfer;
with Files.Operations.Support;
with Files.Types;
with Files.Undo.History;
with Hostkit.Metadata_Copy;

package body Files.Operations.Replacing is
   use Ada.Strings.Unbounded;
   package History renames Files.Undo.History;

   --  Give Staged all Target has beside its bytes and its time of change.
   function Dressed_As (Staged, Target : String) return Boolean is
      Metadata : Hostkit.Metadata_Copy.Snapshot := Hostkit.Metadata_Copy.Capture (Target);
      Times    : Hostkit.Metadata_Copy.Entry_Times;
   begin
      if not Hostkit.Metadata_Copy.Is_Available (Metadata)
        or else not Hostkit.Metadata_Copy.Capture_Times (Staged, Times)
      then
         return False;
      end if;
      Hostkit.Metadata_Copy.Set_Times (Metadata, Times);
      return Hostkit.Metadata_Copy.Apply (Metadata, Staged, Preserve_Ownership => True);
   end Dressed_As;

   function Put_In_Place
     (Model  : in out Files.Model.Window_Model;
      Staged : String;
      Target : String;
      Undo   : out Files.Operations.Undo_Recording.Undo_Outcome)
      return Files.File_System.Mutation_Result
   is
      Held, Held_Identity, Identity, Revision : Files.Types.UString;
      Result    : Files.File_System.Mutation_Result;
      Originals : History.Recorded_Original_Vectors.Vector;
      Path      : constant Files.Types.UString := To_Unbounded_String (Target);

      --  Staged is at Target, its bytes on the disk before its name. A plain
      --  move would do neither that nor say the revision its Undo needs.
      function Published return Boolean is
        (Files.Operations.Support.Publish_Staged (Staged, Target, Identity, Revision));
   begin
      Undo := Files.Operations.Undo_Recording.Undo_Covered;
      if not Dressed_As (Staged, Target) then
         return (Success => False, Error_Key => To_Unbounded_String ("error.replace.failed"));
      end if;
      Result := Files.File_System.Recovery_Registry.Preserve_For_Replace (Target, Held);
      if Length (Held) > 0 then
         Held_Identity := To_Unbounded_String (Files.File_Identities.Token (To_String (Held)));
      end if;
      if Result.Success and then not Published then
         Identity := Null_Unbounded_String;
         Result := (Success => False, Error_Key => To_Unbounded_String ("error.replace.failed"));
         Files.File_System.Transfer.Put_Back_Replaced (Held, Held_Identity, Target, Result);
      end if;
      if Length (Held) > 0 then
         Originals.Append
           (History.Recorded_Original'
              (Original   => (Trash => Held, Identity => Held_Identity, Target => Path),
               Provenance => History.Published));
      end if;
      if Length (Identity) > 0 then
         Undo := Files.Operations.Undo_Recording.Record_Undo
           (Model, History.Undo_Delete_Created,
            History.Recorded_Item_Vectors.To_Vector
              (History.Recorded_Item'
                 (Item       => (From => Path, Identity => Identity, Tree_Revision => Revision, others => <>),
                  Provenance => History.Published), 1),
            Redoable => False,
            Replaced => Originals);
      elsif not Originals.Is_Empty then
         --  Neither is there: Undo brings the old one back.
         Undo := Files.Operations.Undo_Recording.Record_Undo
           (Model, History.Undo_Restore_Trash,
            History.Recorded_Item_Vectors.To_Vector
              (History.Recorded_Item'
                 (Item       => (From => Held, To => Path, Identity => Held_Identity, others => <>),
                  Provenance => History.Published), 1),
            Redoable => False);
      end if;
      return Result;
   end Put_In_Place;

end Files.Operations.Replacing;

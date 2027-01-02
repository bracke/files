with Ada.Containers.Indefinite_Ordered_Maps;
with Hostkit.Fs;
with Hostkit.Metadata_Copy;
with Files.IO.Fs_Primitives;
with Files.Protocol_Names;
with Interfaces;
with Ada.Streams;
with Files.Diagnostics;
with Ada.Directories;
with Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with Files.Jobs.Context;
with Files.File_Identities;
with Files.IO.Errors;
with CryptoLib.Hashes;
with Files.File_System.Digests;
with Files.IO.Durability;
with Hostkit.Durability;
with Hostkit.Errors;
with Hostkit.Metadata;
with Hostkit.Regular_Files;

package body Files.File_System.Copying is

   use Files.File_System.Support;

   --  The entry a copy stage holds before it is published.
   Payload_Name : String renames Files.Protocol_Names.Stage_Payload;

   --  A file a walk has copied, by its source identity: where its copy is,
   --  and the identities, revisions and digest a later name of the same
   --  inode is checked against before it is linked to that copy.
   type Copied_File is record
      Path, Identity, Source_Revision, Destination_Revision, Content_Digest : Files.Types.UString;
   end record;
   package Copied_File_Maps is new Ada.Containers.Indefinite_Ordered_Maps
     (Key_Type => String, Element_Type => Copied_File);

   --  @param Batch Batch journal to load.
   --  @return Verified source-to-destination records for this batch.
   function Load_Links (Batch : Files.Jobs.Copy_Context.Session) return Copied_File_Maps.Map;

   --  @param Batch Batch journal to update.
   --  @param Links Source identity records, including this newly published root.
   --  @param Stage Private payload prefix to replace after publication.
   --  @param Destination Published payload prefix.
   procedure Save_Links
     (Batch : Files.Jobs.Copy_Context.Session; Links : Copied_File_Maps.Map; Stage, Destination : String);

   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Kind;
   use type Interfaces.Unsigned_64;

   procedure Check_Copy_Destination (Source, Destination : String) is
   begin
      if Hostkit.Fs.Is_Link (Source) or else Files.IO.Fs_Primitives.Kind (Source) /= Ada.Directories.Directory then
         return;
      end if;
      declare
         --  Links resolved, on Windows too: a copy into its own tree reached
         --  through a link or junction is still a copy into its own tree.
         Original : constant String := Files.IO.Fs_Primitives.Real_Name (Source);
         Identity : constant String := Files.File_Identities.Token (Source);
         Parent : UString := To_Unbounded_String
           (Files.IO.Fs_Primitives.Real_Name (Files.IO.Fs_Primitives.Parent_Directory (Destination)));
      begin
         if Original = "" or else Length (Parent) = 0 then
            raise Ada.Directories.Use_Error;
         end if;
         loop
            if To_String (Parent) = Original
              or else (Identity /= "" and then Files.File_Identities.Token (To_String (Parent)) = Identity)
            then
               raise Ada.Directories.Use_Error;
            end if;
            declare
               Next : constant String :=
                 Files.IO.Fs_Primitives.Real_Name (Hostkit.Fs.Join (To_String (Parent), ".."));
            begin
               if Next = "" then
                  raise Ada.Directories.Use_Error;
               end if;
               exit when Next = To_String (Parent);
               Parent := To_Unbounded_String (Next);
            end;
         end loop;
      end;
   end Check_Copy_Destination;

   function Load_Links (Batch : Files.Jobs.Copy_Context.Session) return Copied_File_Maps.Map is
      Items : constant Files.Types.String_Vectors.Vector := Files.Jobs.Copy_Context.Records (Batch);
      Links : Copied_File_Maps.Map;
   begin
      --  Copy_Context is deliberately only a bounded transport.  Validate
      --  the hard-link schema here before a persisted pathname can be used
      --  for identity checks, digest reads, or link creation.
      if not Files.Jobs.Copy_Context.Valid (Items) then
         raise Ada.Directories.Use_Error;
      end if;
      for Position in 1 .. Files.Jobs.Copy_Context.Record_Count (Items) loop
         declare
            Item : constant Files.Jobs.Copy_Context.Copy_Record := Files.Jobs.Copy_Context.Decode (Items, Position);
         begin
            Links.Insert
              (To_String (Item.Source_Identity),
               (Path                 => Item.Destination_Path,
                Identity             => Item.Destination_Identity,
                Source_Revision      => Item.Source_Revision,
                Destination_Revision => Item.Destination_Revision,
                Content_Digest       => Item.Content_Digest));
         end;
      end loop;
      return Links;
   end Load_Links;

   procedure Save_Links
     (Batch : Files.Jobs.Copy_Context.Session; Links : Copied_File_Maps.Map; Stage, Destination : String) is
      Items : Files.Types.String_Vectors.Vector;
   begin
      for Cursor in Links.Iterate loop
         declare
            Item : constant Copied_File := Copied_File_Maps.Element (Cursor);
         begin
            Files.Jobs.Copy_Context.Encode
              ((Source_Identity      => To_Unbounded_String (Copied_File_Maps.Key (Cursor)),
                Source_Revision      => Item.Source_Revision,
                Content_Digest       => Item.Content_Digest,
                Destination_Path     =>
                  To_Unbounded_String (Hostkit.Fs.Rebase (To_String (Item.Path), Stage, Destination)),
                Destination_Identity => Item.Identity,
                Destination_Revision => Item.Destination_Revision),
               Items);
         end;
      end loop;
      Files.Jobs.Copy_Context.Save (Batch, Items);
   end Save_Links;

   --  What one copy walk carries through every level of the tree: how it
   --  is stopped, what it keeps, what it shares, and what it reports.
   type Copy_Walk is limited record
      Cancel                 : Cancellation_Check := Job_Cancelled;
      Times                  : Source_Time_Maps.Map;
      Preserve_Ownership     : Boolean := False;
      --  Files already copied, by source identity: hard links stay links.
      Copied_Files           : Copied_File_Maps.Map;
      Shared_Batch           : Boolean := False;
      --  Each regular file is flushed to the device through the descriptor
      --  that wrote it, before its metadata is set (a move removes its
      --  source after the walk; Windows may then make the file read-only).
      Durable                : Boolean := False;
      --  Each regular file is put on the device, read back from there and
      --  compared with what was read of its source.
      Checked                : Boolean := False;
      --  Whether to digest the root file's bytes, and the digest.
      Want_Root_Digest       : Boolean := False;
      Root_Digest            : Files.Types.UString;
      --  The destination refused a hard link and held nothing where it was
      --  refused: it takes none (FAT, exFAT, many network mounts). Every
      --  further name of a linked inode is then copied straight away,
      --  without reading the source and the first copy to check a link
      --  that would be refused again.
      Links_Refused          : Boolean := False;
   end record;

   procedure Copy_Node
     (Source_Path      : String;
      Destination_Path : String;
      Depth            : Natural;
      Walk             : in out Copy_Walk);

   --  Copy_Node on a large stack (On_Large_Stack): its 1024 levels take about
   --  2 KB each.
   procedure Copy_Node_Deep
     (Source_Path      : String;
      Destination_Path : String;
      Depth            : Natural;
      Walk             : in out Copy_Walk)
   is
      procedure Copy is
      begin
         Copy_Node (Source_Path, Destination_Path, Depth, Walk);
      end Copy;
   begin
      On_Large_Stack (Copy'Access);
   end Copy_Node_Deep;

   --  Give an entry just published from its private stage (a copy, or what
   --  Compress or Extract made) the access its new folder hands down, and
   --  its revision afresh where that changed it. The entry is already
   --  published, so nothing here raises: a caller must still record it.
   --  Cancellation is no longer heeded (the work is done), and a failure
   --  keeps the revision it was published with.
   --  @param Path The published entry.
   --  @param Revision Its revision at publication; read again for a folder
   --    where inheriting wrote the change times it reads (Windows:
   --    Hostkit.Metadata.Inherit_Rewrites_Change_Times).
   procedure Inherit_Destination_Access
     (Path     : String;
      Revision : in out Files.Types.UString)
   is
      Published : constant Files.Types.UString := Revision;
   begin
      --  The stage handed the payload its owner-only access, and a rename
      --  into place keeps that on Windows. What the destination hands down
      --  is the copy's, as for any file made there (files copies no DACL: a
      --  copy inherits, as Explorer's does). A failure leaves the copy
      --  owner-only, which is no reason to undo a finished copy.
      if not Hostkit.Metadata.Inherit_From_Parent (Path) then
         return;
      end if;
      --  Inheriting wrote the change time of every entry it reached, which a
      --  folder's revision reads for the files inside it: take it afresh, or
      --  Undo and crash recovery would see a changed copy. A file's revision
      --  leaves the change time out.
      if Hostkit.Metadata.Inherit_Rewrites_Change_Times
        and then not Hostkit.Fs.Is_Link (Path)
        and then Files.IO.Fs_Primitives.Kind (Path) = Ada.Directories.Directory
      then
         declare
            Fresh : constant String := Tree_Revision_Of (Path, Cancel => null);
         begin
            if Fresh /= "" then
               Revision := To_Unbounded_String (Fresh);
            end if;
         end;
      end if;
   exception
      when Failure : others =>
         --  A concurrent change (or anything else) while re-reading: the
         --  copy stays published and recorded with its pre-inherit revision.
         Files.Diagnostics.Note (Failure, "Files.File_System.Copying");
         Revision := Published;
   end Inherit_Destination_Access;

   function Publish_From_Stage
     (Staged, Target, Source, Identity : String;
      Revision                         : in out Files.Types.UString;
      Flush                            : Publish_Flush) return Boolean
   is
      use type Hostkit.Durability.Outcome;
      Staged_Revision : constant String := To_String (Revision);
   begin
      if Flush = Flush_Tree_And_Folder and then Files.IO.Durability.Sync_Tree (Staged) = Hostkit.Durability.Failed then
         return False;
      end if;
      Files.Jobs.Context.Intend_Created (Target, Source, Identity, Staged_Revision);
      if not Move_No_Replace (Staged, Target) then
         return False;
      end if;
      Inherit_Destination_Access (Target, Revision);
      --  A helper stopped before the record below still has the entry found
      --  with the revision it has now, not the one its first intent named.
      if To_String (Revision) /= Staged_Revision then
         Files.Jobs.Context.Intend_Created (Target, Source, Identity, To_String (Revision));
      end if;
      Files.Jobs.Context.Record_Created (Target, Source, Identity, To_String (Revision));
      --  The new name on the device. The entry is published and recorded
      --  whatever this answers, as Durable_Writes.Publish's callers take a
      --  Published_Not_Durable write: its contents are on the device, only
      --  the name may be lost to a crash. The failure is traced.
      if Flush = Flush_Tree_And_Folder
        and then Files.IO.Durability.Sync_Directory (Files.IO.Fs_Primitives.Parent_Directory (Target))
          = Hostkit.Durability.Failed
      then
         Files.Diagnostics.Trace ("Files.File_System", "published_not_durable=" & Target);
      end if;
      return True;
   end Publish_From_Stage;

   procedure Copy_To_New_Path
     (Source_Path, Destination_Path : String;
      Identity, Tree_Revision_Value : out Files.Types.UString;
      Cancel : Cancellation_Check := Job_Cancelled;
      Times : Source_Time_Maps.Map := Source_Time_Maps.Empty_Map;
      Purpose : Copy_Purpose := For_Copy;
      Batch : Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Empty_Session;
      Root_Digest : access Files.Types.UString := null)
   is
      Stage : UString;
      Walk  : Copy_Walk :=
        (Cancel                 => Cancel,
         Times                  => Times,
         Preserve_Ownership     => Purpose = For_Move,
         Copied_Files           => Load_Links (Batch),
         Shared_Batch           => Files.Jobs.Copy_Context.Directory (Batch) /= "",
         Durable                => Purpose = For_Move,
         Checked                => Files.Jobs.Copy_Context.Is_Checked (Batch),
         Want_Root_Digest       => True,
         Root_Digest            => Null_Unbounded_String,
         Links_Refused          => False);
      Copied_Digest : Files.Types.UString renames Walk.Root_Digest;

      --  The entry the stage holds, once there is a stage.
      function Payload return String is (Hostkit.Fs.Join (To_String (Stage), Payload_Name));

      --  Remove the stage, if there is one; a refusal is noted, never raised:
      --  after publication leftover staging must not falsify the result, and
      --  on a failure the failure itself is what the caller hears of.
      procedure Discard_Stage is
         Removed : Boolean;
         pragma Unreferenced (Removed);
      begin
         if Length (Stage) > 0 then
            Removed := Files.Jobs.Context.Discard_Stage (To_String (Stage));
         end if;
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.File_System.Copying");
      end Discard_Stage;
   begin
      if Root_Digest /= null then
         Root_Digest.all := Null_Unbounded_String;
      end if;
      Identity := Null_Unbounded_String;
      Tree_Revision_Value := Null_Unbounded_String;
      Check_Copy_Destination (Source_Path, Destination_Path);
      Stage := To_Unbounded_String (Create_Stage (Files.IO.Fs_Primitives.Parent_Directory (Destination_Path)));
      Copy_Node_Deep (Source_Path, Payload, 0, Walk);
      Identity := To_Unbounded_String (Files.File_Identities.Token (Payload));
      if Root_Digest /= null then
         Root_Digest.all := Copied_Digest;
      end if;
      if not Hostkit.Fs.Is_Link (Payload)
        and then Files.IO.Fs_Primitives.Kind (Payload) = Ada.Directories.Ordinary_File
      then
         declare
            Revision : constant String := Files.File_Identities.Revision (Payload, False);
         begin
            if Revision /= "" and then Length (Copied_Digest) = 64 then
               Tree_Revision_Value := To_Unbounded_String
                 ("file:" & Revision & ":" & To_String (Copied_Digest));
            end if;
         end;
      else
         Tree_Revision_Value := To_Unbounded_String (Tree_Revision_Of (Payload, Cancel));
      end if;
      --  Never publish an unidentifiable payload: Undo and crash recovery
      --  could not verify it afterward, even if staging succeeded.
      if Length (Identity) = 0
        or else (not Hostkit.Fs.Is_Link (Payload) and then Length (Tree_Revision_Value) = 0)
      then
         raise Ada.Directories.Use_Error;
      end if;
      --  The walk flushed what a move needs (Durable); a move's caller
      --  syncs the published copy (Sync_Copy) before it removes the source.
      if not Publish_From_Stage
        (Payload, Destination_Path, Source_Path, To_String (Identity), Tree_Revision_Value, No_Flush)
      then
         raise Ada.Directories.Use_Error;
      end if;
      --  Only a published copy is a link target for the rest of the batch: a
      --  journal naming a destination the publish refused would make a later
      --  hard link to the same file fail its identity check instead of being
      --  copied. A crash between the two, or a journal the disk refuses now,
      --  only costs a later copy instead of a link: the published copy stands.
      begin
         Save_Links (Batch, Walk.Copied_Files, Payload, Destination_Path);
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.File_System.Copying");
      end;
      Discard_Stage;
   exception
      when others =>
         declare
            --  Why the copy failed: what removing its stage runs into is no reason.
            Code : constant Integer := Files.IO.Errors.Last_Code;
         begin
            Discard_Stage;
            Files.IO.Errors.Adopt_Code (Code);
         end;
         raise;
   end Copy_To_New_Path;

   --  Stop a copy the user or the job cancelled.
   procedure Check_Cancelled (Walk : Copy_Walk) is
   begin
      if Walk.Cancel /= null and then Walk.Cancel.all then
         raise Program_Error;
      end if;
   end Check_Cancelled;

   --  What one Copy_Node step learns as it goes. Limited, so passed by
   --  reference: Owned is still right in the walk's handler after a raise.
   type Node_State is limited record
      --  Whether the destination is this step's to remove on failure.
      Owned           : Boolean := False;
      Source_Identity : Files.Types.UString;
      Source_Revision : Files.Types.UString;
      --  Whether the source is (or may be) one inode of several to keep as links.
      Track_Hard_Link : Boolean := False;
      --  The digest of the bytes Copy_File_Bytes read and wrote, when asked.
      Copied_Digest   : Files.Types.UString;
   end record;

   --  The SHA-256 of an entry's content: a regular file's bytes, a link's target.
   function Content_Digest (Path : String; Walk : Copy_Walk) return String is
   begin
      Digest_Reads := Digest_Reads + 1;
      if Hostkit.Fs.Is_Link (Path) then
         declare
            Target : UString;
         begin
            if not Hostkit.Fs.Read_Link_Target (Path, Target) then
               raise Ada.Directories.Use_Error;
            end if;
            return Files.File_System.Digests.SHA256_Hex (To_String (Target));
         end;
      end if;
      --  Use the descriptor-pinned, no-follow regular-file reader.  A
      --  pathname open after the classification above could otherwise
      --  follow a replacement symlink or block on a replacement FIFO.
      return Regular_File_Digest (Path, Walk.Cancel);
   end Content_Digest;

   --  Make Destination a hard link to the copy of Source's inode already made
   --  in this walk, after checking neither changed since.
   --
   --  @return False when Source is not an inode the walk copied before,
   --  that copy or the source changed since, or the destination refused the
   --  link and holds nothing there (Destination is then copied).
   function Copy_Hard_Link
     (Source_Path      : String;
      Destination_Path : String;
      Walk             : in out Copy_Walk;
      Metadata         : in out Hostkit.Metadata_Copy.Snapshot;
      Wants_Digest     : Boolean;
      State            : in out Node_State)
      return Boolean
   is separate;

   --  Copy a regular file's bytes into a new file, sparse where the source
   --  reads as zeros, flushed when the walk is durable; digested when asked
   --  (into State.Copied_Digest, and the walk's root digest for the root).
   --  Encrypted makes the new file encrypted before its first byte (an EFS
   --  source on Windows): the copy fails rather than land decrypted.
   procedure Copy_File_Bytes
     (Source_Path      : String;
      Destination_Path : String;
      Walk             : in out Copy_Walk;
      Wants_Digest     : Boolean;
      Encrypted        : Boolean;
      State            : in out Node_State)
   is separate;

   procedure Copy_Node
     (Source_Path      : String;
      Destination_Path : String;
      Depth            : Natural;
      Walk             : in out Copy_Walk)
   is separate;

end Files.File_System.Copying;

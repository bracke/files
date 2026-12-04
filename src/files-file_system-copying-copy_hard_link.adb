separate (Files.File_System.Copying)
   function Copy_Hard_Link
     (Source_Path      : String;
      Destination_Path : String;
      Walk             : in out Copy_Walk;
      Metadata         : in out Hostkit.Metadata_Copy.Snapshot;
      Wants_Digest     : Boolean;
      State            : in out Node_State)
      return Boolean
   is
      Copied_Files    : Copied_File_Maps.Map renames Walk.Copied_Files;
      Source_Identity : Files.Types.UString renames State.Source_Identity;
      Source_Revision : Files.Types.UString renames State.Source_Revision;
      Links : Interfaces.Unsigned_64;
   begin
      --  A destination that refused a link takes none: every name from now
      --  on is a copy of its own, with nothing to identify, digest or
      --  record for a link no later name could make.
      if Walk.Links_Refused then
         State.Track_Hard_Link := False;
         return False;
      end if;
      Links := Hostkit.Metadata_Copy.Link_Count (Metadata);
      if Walk.Shared_Batch or else Links > 1 then
         Source_Identity := To_Unbounded_String (Files.File_Identities.Token (Source_Path));
         Source_Revision := To_Unbounded_String (Files.File_Identities.Revision (Source_Path, False));
         if Length (Source_Identity) = 0 then
            raise Ada.Directories.Use_Error;
         end if;
         State.Track_Hard_Link := Links > 1 or else Copied_Files.Contains (To_String (Source_Identity));
      end if;
      if Length (Source_Identity) > 0 and then Copied_Files.Contains (To_String (Source_Identity)) then
         declare
            First : constant Copied_File := Copied_Files.Element (To_String (Source_Identity));
         begin
            --  The source is the inode already copied, unchanged since, and
            --  the first copy still holds what was written: in a retried
            --  batch it is a published file that may have been edited (a
            --  same-size edit with its time put back shows only in content).
            --  When either moved, a link would carry the wrong bytes: this
            --  name gets a copy of its own instead, which then stands for the
            --  inode in the rest of the walk (Record_Hard_Link replaces it).
            if Files.File_Identities.Revision (Source_Path, False) /= To_String (First.Source_Revision)
              or else Content_Digest (Source_Path, Walk) /= To_String (First.Content_Digest)
              or else Files.File_Identities.Token (To_String (First.Path)) /= To_String (First.Identity)
              or else Files.File_Identities.Revision (To_String (First.Path), False)
                /= To_String (First.Destination_Revision)
              or else Content_Digest (To_String (First.Path), Walk) /= To_String (First.Content_Digest)
            then
               State.Track_Hard_Link := True;
               return False;
            end if;
            --  A destination that takes no hard links (FAT, exFAT, many
            --  network mounts) or a first copy at its link limit refuses
            --  the link and leaves nothing: this name gets a copy of its
            --  own, which then stands for the inode in the rest of the walk.
            --  Only the link limit (EMLINK) is that one file's: any other
            --  refusal is taken as the volume's, so the rest of the walk
            --  copies without trying (Links_Refused). Mistaking a passing
            --  failure for the volume's costs links, never content.
            --  Anything left where the link was refused is not this walk's.
            Files.IO.Errors.Clear_Os_Error;
            if Refuse_Hard_Links
              or else not Hostkit.Fs.Create_Hard_Link (To_String (First.Path), Destination_Path)
            then
               declare
                  At_Limit : constant Boolean :=
                    not Refuse_Hard_Links and then Files.IO.Errors.Os_Error_Is (Hostkit.Errors.Too_Many_Links);
               begin
                  if Files.IO.Fs_Primitives.Entry_Is_Absent (Destination_Path) then
                     --  The copy stands for the inode only where later
                     --  names can still link to it.
                     State.Track_Hard_Link := At_Limit;
                     Walk.Links_Refused := not At_Limit;
                     return False;
                  end if;
               end;
               raise Ada.Directories.Use_Error;
            end if;
            State.Owned := True;
            --  The new link is the first copy's inode (same identity), so
            --  its content is that copy's; only metadata can have moved.
            if Files.File_Identities.Revision (Source_Path, False) /= To_String (First.Source_Revision)
              or else Files.File_Identities.Token (To_String (First.Path)) /= To_String (First.Identity)
              or else Files.File_Identities.Token (Destination_Path) /= To_String (First.Identity)
              or else Files.File_Identities.Revision (To_String (First.Path), False)
                /= To_String (First.Destination_Revision)
              or else Files.File_Identities.Revision (Destination_Path, False)
                /= To_String (First.Destination_Revision)
            then
               raise Ada.Directories.Use_Error;
            end if;
            Check_Cancelled (Walk);
            Metadata := Hostkit.Metadata_Copy.No_Snapshot;
            if Wants_Digest and then not Hostkit.Fs.Is_Link (Source_Path) then
               Walk.Root_Digest := First.Content_Digest;
            end if;
            return True;
         end;
      end if;
      return False;
   end Copy_Hard_Link;

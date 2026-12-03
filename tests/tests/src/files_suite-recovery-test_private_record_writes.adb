with Files.IO.Durable_Writes.Testing;
with Files.Undo.Journal.Testing;
with Ada.Streams;
with Files.IO.Durable_Writes;
with Files.Undo.Journal;
separate (Files_Suite.Recovery)
   --  Durable_Writes.Write_Private_File, under the history journal, the job
   --  records and the copy links: the file is private to its owner on every
   --  host (the journal lists every path the user touched), an entry
   --  already there is refused and kept, a writer that fails leaves nothing,
   --  and Remove_Owned removes only the file it made.
   procedure Test_Private_Record_Writes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temporary : constant String := Join (Root, "record.tmp");
      Identity  : Unbounded_String;
      Raised    : Boolean;

      procedure Write_Text (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         String'Write (Stream, "record");
      end Write_Text;

      procedure Write_Fails (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         String'Write (Stream, "part");
         raise Program_Error;
      end Write_Fails;

      --  Private by the host's own rule (owner and access list on Windows,
      --  owner, mode and ACL elsewhere), and where mode bits are native, with
      --  no group or other bit either.
      function Owner_Only (Path : String) return Boolean is
         Known : Boolean;
         Bits  : constant Natural := Hostkit.Metadata.File_Permission_Bits (Path, Known);
      begin
         return Hostkit.Metadata.Private_To_Current_User (Path)
           and then (not Hostkit.Metadata.Mode_Bits_Are_Native or else (Known and then Bits mod 8#100# = 0));
      end Owner_Only;
   begin
      Reset_Root;
      Files.IO.Durable_Writes.Testing.Write_Private_File (Temporary, Write_Text'Access, Identity);
      Assert (File_Is (Temporary, "record"), "the record is written");
      Assert (Length (Identity) > 0, "and its identity returned");
      Assert (Owner_Only (Temporary), "and nobody but its owner can read it");

      Raised := False;
      declare
         Again : Unbounded_String;
      begin
         Files.IO.Durable_Writes.Testing.Write_Private_File (Temporary, Write_Text'Access, Again);
      exception
         when others =>
            Raised := True;
      end;
      Assert (Raised and then File_Is (Temporary, "record"), "an entry already there is refused, and kept");

      Files.IO.Durable_Writes.Remove_Owned (Temporary, "not-its-identity");
      Assert (Ada.Directories.Exists (Temporary), "Remove_Owned keeps a file it did not make");
      Files.IO.Durable_Writes.Remove_Owned (Temporary, To_String (Identity));
      Assert (not Ada.Directories.Exists (Temporary), "and removes the one it did");

      Raised := False;
      begin
         Files.IO.Durable_Writes.Testing.Write_Private_File (Temporary, Write_Fails'Access, Identity);
      exception
         when others =>
            Raised := True;
      end;
      Assert (Raised and then not Ada.Directories.Exists (Temporary), "a writer that fails leaves nothing behind");

      --  The history journal itself.
      Files.Undo.Journal.Testing.Save_Stacks
        (Root, Files.Undo.History.Undo_Entry_Vectors.Empty_Vector, Files.Undo.History.Undo_Entry_Vectors.Empty_Vector,
         Mode => Files.Undo.Journal.Must_Commit);
      Assert (Ada.Directories.Exists (Join (Root, "history")), "the history journal is written");
      Assert (Owner_Only (Join (Root, "history")), "owner-only");
   end Test_Private_Record_Writes;

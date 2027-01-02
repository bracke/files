private with Ada.Finalization;
with Files.Types;

--  Private batch journal shared by consecutive copy helpers and history retries.
package Files.Jobs.Copy_Context is
   type Session is private;

   --  @return The session of no batch: an isolated copy.
   function Empty_Session return Session;

   --  @return A reference-counted private batch directory.
   function Create return Session;

   --  Have the batch's copies read back from the disk they were written to and
   --  compared with what was read: kept by the session, in no file.
   --  @param Batch Copy batch, or the empty session.
   --  @param Value Whether they are.
   procedure Set_Checked (Batch : in out Session; Value : Boolean);

   --  @param Batch Copy batch, or the empty session.
   --  @return Set_Checked's answer; False before it.
   function Is_Checked (Batch : Session) return Boolean;

   --  @param Batch Copy batch, or the empty session.
   --  @return Private directory, or empty for an isolated copy.
   function Directory (Batch : Session) return String;

   --  One verified hard link a copy batch has made: the source file it
   --  copied and the destination file later sources sharing that identity
   --  are linked to.  The journal stores each record as Fields_Per_Record
   --  consecutive strings, in the order of the components below.
   type Copy_Record is record
      Source_Identity      : Files.Types.UString;
      Source_Revision      : Files.Types.UString;
      Content_Digest       : Files.Types.UString;
      Destination_Path     : Files.Types.UString;
      Destination_Identity : Files.Types.UString;
      Destination_Revision : Files.Types.UString;
   end record;

   --  How many journal strings one Copy_Record occupies.
   Fields_Per_Record : constant := 6;

   --  @param Items Serialized records.
   --  @return True when Items is whole records, each one trustworthy (every
   --    field present and NUL-free, the destination an absolute path), with
   --    no source identity twice.
   function Valid (Items : Files.Types.String_Vectors.Vector) return Boolean;

   --  @param Item Record to serialize.
   --  @param Into Journal strings Item is appended to.
   procedure Encode (Item : Copy_Record; Into : in out Files.Types.String_Vectors.Vector);

   --  @param Items Serialized records.
   --  @param Position One-based record number, at most Record_Count (Items).
   --  @return The record at Position, unchecked; ask Valid first.
   function Decode (Items : Files.Types.String_Vectors.Vector; Position : Positive) return Copy_Record;

   --  @param Items Serialized records.
   --  @return How many whole records Items holds.
   function Record_Count (Items : Files.Types.String_Vectors.Vector) return Natural is
     (Natural (Items.Length) / Fields_Per_Record);

   --  @param Batch Batch whose verified hard-link records to read.
   --  @return Serialized source identity/revision/content digest and destination path/identity/revision groups.
   function Records (Batch : Session) return Files.Types.String_Vectors.Vector;

   --  @param Batch Batch that owns the journal.
   --  @param Items Verified hard-link records to publish atomically.
   procedure Save (Batch : Session; Items : Files.Types.String_Vectors.Vector);
   --  @param Path Absolute parent-owned batch directory borrowed by a copy helper.
   --  @return A non-owning view of its copy journal.
   --  @exception Ada.Directories.Use_Error when Path is empty, relative, too
   --    long, or contains NUL.
   function Borrow (Path : String) return Session;
private
   --  The batch's reserved job (Files.Jobs.Process), completed in the body so
   --  that this spec -- and Files.File_System's, which names Session -- does
   --  not depend on the job layer. Shared by reference count, like the job
   --  session it holds.
   type Batch_State;
   type Batch_Access is access Batch_State;

   type Session is new Ada.Finalization.Controlled with record
      Shared   : Batch_Access;
      Borrowed : Files.Types.UString;
      Checked  : Boolean := False;
   end record;
   overriding procedure Adjust (Batch : in out Session);
   overriding procedure Finalize (Batch : in out Session);
end Files.Jobs.Copy_Context;

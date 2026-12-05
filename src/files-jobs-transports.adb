with Files.Text_Basics;
with Files.Hex_Text;
with Files.Protocol_Names;
with Files.IO.Fs_Primitives;
with Files.Timing;
with Files.Diagnostics;
with Ada.Calendar;
with Ada.Directories;
with Ada.IO_Exceptions;
with Ada.Streams;
with Ada.Strings.Unbounded;
with Interfaces;

with CryptoLib.OS_Random;
with Files.IO.Record_Fields;
with Files.IO.Durable_Writes;
with Files.File_Identities;
with Files.IO.Lease_Streams;
with Files.IO.Private_Directories;
with Hostkit.Fs;
with Files.Name_Parts;

package body Files.Jobs.Transports is
   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Ada.Streams.Stream_Element_Array;
   use type Ada.Streams.Stream_Element_Offset;
   use type Hostkit.Lease_Files.Open_Outcome;
   use type Interfaces.Unsigned_64;
   use type Files.IO.Private_Directories.Create_Result;

   Marker_Header : constant String := "files-job-transport-4";
   Retiring_Header : constant String := "files-job-transport-retiring-4";
   Truncated_Lease_Header : constant String := "files-job-transport-3";
   Truncated_Retiring_Header : constant String := "files-job-transport-retiring-3";
   Unbound_Marker_Header : constant String := "files-job-transport-2";
   Pre_Lease_Marker_Header : constant String := "files-job-transport-1";
   Marker_Name   : constant String := Files.Protocol_Names.Transport_Marker;
   Lease_Name    : constant String := Files.Protocol_Names.Transport_Lease;
   Transport_Prefix : constant String := Files.Protocol_Names.Transport_Prefix;
   Witness_Prefix : constant String := ".files-job-creation-";
   --  Hostkit.Lease_Files.Create makes a lease under this temporary name in
   --  the lease's folder (its spec says so) and renames it into place; a
   --  creator that died in between leaves it behind in the transport.
   Lease_Temporary_Prefix : constant String := ".hostkit-lease-";
   Max_Marker_Header_Length : constant := Files.IO.Record_Fields.Max_Header_Length;
   Max_Marker_Path_Length : constant := Files.IO.Record_Fields.Max_Path_Length;
   Max_Marker_Token_Length : constant := Files.IO.Record_Fields.Max_Token_Length;
   Max_Marker_Bytes : constant := 64 * 1024;

   Preparing_Witness : constant Ada.Streams.Stream_Element_Array := Files.IO.Record_Fields.To_Bytes ("prepare4");
   Published_Witness : constant Ada.Streams.Stream_Element_Array := Files.IO.Record_Fields.To_Bytes ("publish4");

   --  How many random bytes name a transport and its witness: the name
   --  spells each as two lower-case hex digits after its prefix.
   Token_Bytes : constant := 16;

   --  What a creation witness says: nothing this version wrote (Unknown),
   --  a transport being made (Preparing), or one published (Published).
   type Witness_Says is (Unknown, Preparing, Published);

   function Held (Owner : Lease) return Boolean is
     (Hostkit.Lease_Files.Is_Held (Owner.Handle));

   function Lease_Token (Handle : Hostkit.Lease_Files.Lease) return String is
      Value : constant Hostkit.Lease_Files.Lease_Identity :=
        Hostkit.Lease_Files.Identity (Handle);
      Nonce : Ada.Streams.Stream_Element_Array (1 .. 16);
      Parts : array (1 .. 5) of Interfaces.Unsigned_64 :=
        [Value.Volume, Value.Low, Value.High, 0, 0];
   begin
      if not Value.Available or else not Hostkit.Lease_Files.Read_At (Handle, Nonce) then
         return "";
      end if;
      for Index in Nonce'Range loop
         declare
            Part : constant Positive := (if Index <= 8 then 4 else 5);
            Shift : constant Natural := Natural ((Index - 1) mod 8) * 8;
         begin
            Parts (Part) := Parts (Part) or Interfaces.Shift_Left
              (Interfaces.Unsigned_64 (Nonce (Index)), Shift);
         end;
      end loop;
      declare
         Result : Unbounded_String;
      begin
         for Part of Parts loop
            Append (Result, Interfaces.Unsigned_64'Image (Part));
         end loop;
         return To_String (Result);
      end;
   end Lease_Token;

   function Witness_State (Handle : Hostkit.Lease_Files.Lease) return Witness_Says is
      State : Ada.Streams.Stream_Element_Array (Preparing_Witness'Range);
   begin
      if Hostkit.Lease_Files.Size (Handle) /= State'Length
        or else not Hostkit.Lease_Files.Read_At (Handle, State)
      then
         return Unknown;
      elsif State = Preparing_Witness then
         return Preparing;
      elsif State = Published_Witness then
         return Published;
      else
         return Unknown;
      end if;
   end Witness_State;

   procedure Release (Owner : in out Lease) is
   begin
      Hostkit.Lease_Files.Release (Owner.Handle);
      Owner.Exclusive := False;
      Owner.Directory := Null_Unbounded_String;
      Owner.Identity := Null_Unbounded_String;
   end Release;

   overriding procedure Finalize (Owner : in out Lease) is
   begin
      Release (Owner);
   end Finalize;

   function Claim_Lease
     (Name  : String;
      Owner : in out Lease) return Claim_Outcome
   is
      Outcome : Hostkit.Lease_Files.Open_Outcome;
   begin
      Outcome := Hostkit.Lease_Files.Open
        (Name, Hostkit.Lease_Files.Exclusive, True, Owner.Handle);
      if Outcome = Hostkit.Lease_Files.Opened then
         Owner.Exclusive := True;
         return Claim_Acquired;
      end if;
      return
        (case Outcome is
           when Hostkit.Lease_Files.Busy => Claim_Busy,
           when Hostkit.Lease_Files.Refused => Claim_Refused,
           when others => Claim_Error);
   end Claim_Lease;

   function Random_Name return String is
      Bytes   : Ada.Streams.Stream_Element_Array (1 .. Token_Bytes);
      Success : Boolean;
      Result  : String (1 .. 2 * Token_Bytes);
      Cursor  : Positive := Result'First;
   begin
      CryptoLib.OS_Random.Fill_OS (Bytes, Success);
      if not Success then
         raise Ada.Directories.Use_Error;
      end if;
      for Byte of Bytes loop
         Result (Cursor .. Cursor + 1) := Files.Hex_Text.Byte_Lower (Natural (Byte));
         Cursor := Cursor + 2;
      end loop;
      return Result;
   end Random_Name;

   --  Whether Name is Prefix then a Random_Name: what a transport and its
   --  creation witness are named.
   function Is_Token_Name (Name : String; Prefix : String) return Boolean is
     (Name'Length = Prefix'Length + 2 * Token_Bytes
      and then Files.Text_Basics.Starts_With (Name, Prefix)
      and then (for all Position in Name'First + Prefix'Length .. Name'Last =>
        Name (Position) in '0' .. '9' | 'a' .. 'f'));

   function Is_Transport_Name (Name : String) return Boolean is
     (Is_Token_Name (Name, Transport_Prefix));

   function Is_Transport_Path (Directory : String) return Boolean is
   begin
      return Is_Transport_Name (Files.Name_Parts.Leaf_Of (Directory))
        and then Files.IO.Fs_Primitives.Full_Name (Files.IO.Fs_Primitives.Parent_Directory (Directory)) =
          Files.IO.Fs_Primitives.Full_Name (Hostkit.Fs.Temp_Directory);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         return False;
   end Is_Transport_Path;

   function Witness_Path (Directory : String) return String is
      Name : constant String := Files.Name_Parts.Leaf_Of (Directory);
   begin
      return Hostkit.Fs.Join
        (Hostkit.Fs.Temp_Directory,
         Witness_Prefix & Name (Name'First + Transport_Prefix'Length .. Name'Last));
   end Witness_Path;

   procedure Forget_Witness (Directory : String; Owner : in out Lease) is
      Path : constant String := Witness_Path (Directory);
      Same : constant Boolean := Held (Owner)
        and then Is_Transport_Path (Directory)
        and then Hostkit.Lease_Files.Path_Matches (Owner.Handle, Path);
   begin
      Release (Owner);
      if Same then
         begin
            Files.IO.Fs_Primitives.Delete_File (Path);
         exception
            when Swallowed : others =>
               Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         end;
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         Release (Owner);
   end Forget_Witness;

   procedure Mark
     (Directory, Owner_Token : String;
      Identity : out Files.Types.UString;
      Header : String := Marker_Header) is
      Marker         : constant String := Hostkit.Fs.Join (Directory, Marker_Name);
      Temp           : constant String := Marker & ".tmp";
      Temp_Identity  : Files.Types.UString;

      --  The marker's record: what the transport is and who owns it.
      procedure Write_Marker (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         String'Output (Stream, Header);
         String'Output (Stream, Directory);
         String'Output (Stream, To_String (Identity));
         String'Output (Stream, Owner_Token);
      end Write_Marker;
   begin
      Identity := To_Unbounded_String (Files.File_Identities.Token (Directory));
      if not Is_Transport_Path (Directory)
        or else Length (Identity) = 0
        or else Owner_Token = ""
        or else Hostkit.Fs.Is_Link (Directory)
        or else not Files.IO.Fs_Primitives.Directory_Exists (Directory)
      then
         raise Ada.Directories.Use_Error;
      end if;
      --  The caller holds the transport alone (a fresh one, or its exclusive
      --  lease), so the temporary's name is its own.
      Files.IO.Durable_Writes.Write_Fixed_Private_File (Temp, Write_Marker'Access, Temp_Identity);
      if not Files.IO.Durable_Writes.Published
        (Files.IO.Durable_Writes.Publish (Temp, Marker))
      then
         --  Only the temporary this call wrote: whatever else sits at that
         --  name is not removed on the strength of its name.
         Files.IO.Durable_Writes.Remove_Owned (Temp, To_String (Temp_Identity));
         raise Ada.Directories.Use_Error;
      end if;
   exception
      when others =>
         Identity := Null_Unbounded_String;
         raise;
   end Mark;

   procedure Create
     (Directory : out Files.Types.UString;
      Identity  : out Files.Types.UString;
      Owner     : out Lease)
   is
      procedure Remove_Failed_Candidate (Candidate : String) is
         procedure Remove_File (Name : String) is
         begin
            --  refusal-safe: a refused file is left, not removed
            if Files.IO.Fs_Primitives.Entry_Exists (Name) then
               Files.IO.Fs_Primitives.Delete_File (Name);
            end if;
         exception
            when Swallowed : others =>
               Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         end Remove_File;
      begin
         --  Only fixed protocol files can exist before Create returns. Remove
         --  each independently so one transient failure does not prevent the
         --  remaining rollback work.
         Remove_File (Hostkit.Fs.Join (Candidate, Marker_Name & ".tmp"));
         Remove_File (Hostkit.Fs.Join (Candidate, Marker_Name));
         Remove_File (Hostkit.Fs.Join (Candidate, Lease_Name));
         begin
            Files.IO.Fs_Primitives.Delete_Directory (Candidate);
         exception
            when Swallowed : others =>
               Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         end;
      end Remove_Failed_Candidate;
   begin
      Release (Owner);
      Directory := Null_Unbounded_String;
      Identity := Null_Unbounded_String;
      for Attempt in 1 .. 100 loop
         declare
            Candidate : constant String :=
              Hostkit.Fs.Join (Hostkit.Fs.Temp_Directory, Transport_Prefix & Random_Name);
            Witness : Lease;
            Witness_Name : constant String := Witness_Path (Candidate);
         begin
            --  The witness is created before the directory. A crash in the
            --  pre-marker window leaves a lockable proof of this attempt.
            case Hostkit.Lease_Files.Create (Witness_Name, Witness.Handle) is
               when Hostkit.Lease_Files.Opened =>
                  null;
               when Hostkit.Lease_Files.Refused =>
                  goto Continue;
               when others =>
                  --  A new random name cannot cure unavailable locking or an
                  --  operating-system error. In particular, do not create a
                  --  hundred failed witness files before reporting failure.
                  raise Ada.Directories.Use_Error;
            end case;
            if not Hostkit.Lease_Files.Write_At
              (Witness.Handle, Preparing_Witness)
            then
               Forget_Witness (Candidate, Witness);
               raise Ada.Directories.Use_Error;
            end if;
            if Files.IO.Private_Directories.Try_Create (Candidate) =
              Files.IO.Private_Directories.Collision
            then
               Forget_Witness (Candidate, Witness);
               goto Continue;
            end if;
            begin
               --  Perform the last potentially allocating output assignment
               --  before publishing either the lease or ownership marker.
               Directory := To_Unbounded_String (Candidate);
               if Hostkit.Lease_Files.Create
                 (Hostkit.Fs.Join (Candidate, Lease_Name), Owner.Handle) /=
                   Hostkit.Lease_Files.Opened
               then
                  raise Ada.Directories.Use_Error;
               end if;
               declare
                  Nonce : aliased Ada.Streams.Stream_Element_Array (1 .. 16);
                  Success : Boolean;
               begin
                  CryptoLib.OS_Random.Fill_OS (Nonce, Success);
                  if not Success or else not Hostkit.Lease_Files.Write_At
                    (Owner.Handle, Nonce)
                  then
                     raise Ada.Directories.Use_Error;
                  end if;
               end;
               Mark (Candidate, Lease_Token (Owner.Handle), Identity);
               Owner.Directory := Directory;
               Owner.Identity := Identity;
               if not Hostkit.Lease_Files.Write_At
                 (Witness.Handle, Published_Witness)
               then
                  raise Ada.Directories.Use_Error;
               end if;
               Forget_Witness (Candidate, Witness);
               return;
            exception
               when others =>
                  Release (Owner);
                  Remove_Failed_Candidate (Candidate);
                  if Files.IO.Fs_Primitives.Entry_Is_Absent (Candidate) then
                     Forget_Witness (Candidate, Witness);
                  end if;
                  Directory := Null_Unbounded_String;
                  Identity := Null_Unbounded_String;
                  raise;
            end;
            <<Continue>>
         end;
      end loop;
      raise Ada.Directories.Use_Error;
   end Create;

   procedure Read_Marker
     (Directory : String;
      Identity  : out Files.Types.UString;
      Owner_Token : out Files.Types.UString;
      Current   : out Boolean;
      Retiring  : out Boolean;
      Valid     : out Boolean;
      Read_Error : out Boolean)
   is
      Input    : aliased Files.IO.Lease_Streams.Input_Stream;
      Marker   : constant String := Hostkit.Fs.Join (Directory, Marker_Name);
      Outcome  : Hostkit.Lease_Files.Open_Outcome;
      Header   : Files.Types.UString;
      Recorded_Directory : Files.Types.UString;
   begin
      Identity := Null_Unbounded_String;
      Owner_Token := Null_Unbounded_String;
      Current := False;
      Retiring := False;
      Valid := False;
      Read_Error := False;
      if Directory = ""
        or else not Is_Transport_Path (Directory)
        or else Hostkit.Fs.Is_Link (Directory)
        or else not Files.IO.Fs_Primitives.Directory_Exists (Directory)
        or else Hostkit.Fs.Is_Link (Marker)
        or else not Files.IO.Fs_Primitives.File_Exists (Marker)
      then
         return;
      end if;
      Outcome := Files.IO.Lease_Streams.Open (Marker, Input);
      if Outcome /= Hostkit.Lease_Files.Opened then
         Files.IO.Lease_Streams.Release (Input);
         Read_Error := Outcome /= Hostkit.Lease_Files.Refused;
         return;
      elsif Files.IO.Lease_Streams.Size (Input) > Max_Marker_Bytes then
         Files.IO.Lease_Streams.Release (Input);
         return;
      end if;
      Header := To_Unbounded_String
        (Files.IO.Record_Fields.Input_String
           (Input'Access, Max_Marker_Header_Length));
      if To_String (Header) not in Marker_Header | Retiring_Header
        | Truncated_Lease_Header | Truncated_Retiring_Header
        | Unbound_Marker_Header | Pre_Lease_Marker_Header
      then
         Files.IO.Lease_Streams.Release (Input);
         return;
      end if;
      Recorded_Directory := To_Unbounded_String
        (Files.IO.Record_Fields.Input_String
           (Input'Access, Max_Marker_Path_Length));
      Identity := To_Unbounded_String
        (Files.IO.Record_Fields.Input_String
           (Input'Access, Max_Marker_Token_Length));
      if To_String (Header) in Marker_Header | Retiring_Header
        | Truncated_Lease_Header | Truncated_Retiring_Header
      then
         Owner_Token := To_Unbounded_String
           (Files.IO.Record_Fields.Input_String
              (Input'Access, Max_Marker_Token_Length));
      end if;
      if not Files.IO.Lease_Streams.End_Of_Stream (Input) then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
      Files.IO.Lease_Streams.Release (Input);
      --  The recorded folder is matched by its generated leaf name, and the
      --  folder itself by identity: the same temporary folder can be spelled
      --  another way by a later session (an 8.3 short name, another case on a
      --  case-folding volume), which Is_Transport_Path has already resolved.
      if Files.Name_Parts.Leaf_Of (To_String (Recorded_Directory)) /= Files.Name_Parts.Leaf_Of (Directory)
        or else Length (Identity) = 0
        or else (To_String (Header) in Marker_Header | Retiring_Header
          | Truncated_Lease_Header | Truncated_Retiring_Header
          and then Length (Owner_Token) = 0)
        or else Files.File_Identities.Token (Directory) /= To_String (Identity)
      then
         Identity := Null_Unbounded_String;
         Owner_Token := Null_Unbounded_String;
         return;
      end if;
      Current := To_String (Header) in Marker_Header | Retiring_Header;
      Retiring := To_String (Header) = Retiring_Header;
      Valid := True;
   exception
      when Ada.IO_Exceptions.End_Error | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
         Files.IO.Lease_Streams.Release (Input);
         Identity := Null_Unbounded_String;
         Owner_Token := Null_Unbounded_String;
         Current := False;
         Retiring := False;
         Valid := False;
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         Files.IO.Lease_Streams.Release (Input);
         Identity := Null_Unbounded_String;
         Owner_Token := Null_Unbounded_String;
         Current := False;
         Retiring := False;
         Valid := False;
         Read_Error := True;
   end Read_Marker;

   procedure Inspect_Marker
     (Directory  : String;
      Identity   : out Files.Types.UString;
      Read_Error : out Boolean)
   is
      Current : Boolean;
      Retiring : Boolean;
      Valid   : Boolean;
      Owner_Token : Files.Types.UString;
   begin
      Read_Marker (Directory, Identity, Owner_Token, Current, Retiring, Valid, Read_Error);
      if not Valid then
         Identity := Null_Unbounded_String;
      end if;
   end Inspect_Marker;

   function Recorded_Identity (Directory : String) return String is
      Identity : Files.Types.UString;
      Current  : Boolean;
      Retiring : Boolean;
      Valid    : Boolean;
      Read_Error : Boolean;
      Owner_Token : Files.Types.UString;
   begin
      Read_Marker (Directory, Identity, Owner_Token, Current, Retiring, Valid, Read_Error);
      return (if Valid then To_String (Identity) else "");
   end Recorded_Identity;

   function Matches (Directory, Expected_Identity : String) return Boolean is
     (Expected_Identity /= ""
      and then Recorded_Identity (Directory) = Expected_Identity);

   function Holds (Owner : Lease; Directory : String) return Boolean is
      Identity : Files.Types.UString;
      Owner_Token : Files.Types.UString;
      Current : Boolean;
      Retiring : Boolean;
      Valid : Boolean;
      Read_Error : Boolean;
      Lease_Path : constant String := Hostkit.Fs.Join (Directory, Lease_Name);
   begin
      if not Held (Owner)
        or else To_String (Owner.Directory) /= Directory
        or else Length (Owner.Identity) = 0
        or else not Hostkit.Lease_Files.Path_Matches (Owner.Handle, Lease_Path)
      then
         return False;
      end if;
      Read_Marker (Directory, Identity, Owner_Token, Current, Retiring, Valid, Read_Error);
      return Valid and then Current
        and then Identity = Owner.Identity
        and then To_String (Owner_Token) = Lease_Token (Owner.Handle);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         return False;
   end Holds;

   function Retire (Owner : Lease; Directory : String) return Boolean is
      Identity : Files.Types.UString;
   begin
      if not Owner.Exclusive or else not Holds (Owner, Directory) then
         return False;
      end if;
      Mark (Directory, Lease_Token (Owner.Handle), Identity, Retiring_Header);
      return Identity = Owner.Identity;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         return False;
   end Retire;

   function Join_Helper (Directory : String; Owner : in out Lease) return Boolean is
      Identity : Files.Types.UString;
      Owner_Token : Files.Types.UString;
      Current : Boolean;
      Retiring : Boolean;
      Valid : Boolean;
      Read_Error : Boolean;
      Lease_Path : constant String := Hostkit.Fs.Join (Directory, Lease_Name);
   begin
      if Held (Owner) then
         return False;
      end if;
      Read_Marker (Directory, Identity, Owner_Token, Current, Retiring, Valid, Read_Error);
      if not Valid or else not Current or else Retiring then
         return False;
      end if;
      if Hostkit.Lease_Files.Open
        (Lease_Path, Hostkit.Lease_Files.Shared, False, Owner.Handle) /=
          Hostkit.Lease_Files.Opened
      then
         return False;
      end if;
      Owner.Directory := To_Unbounded_String (Directory);
      Owner.Identity := Identity;
      if not Holds (Owner, Directory) then
         Release (Owner);
         return False;
      end if;
      Read_Marker (Directory, Identity, Owner_Token, Current, Retiring, Valid, Read_Error);
      if not Valid or else Retiring then
         Release (Owner);
         return False;
      end if;
      return True;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         Release (Owner);
         return False;
   end Join_Helper;

   function Claim_Abandoned
     (Directory, Expected_Identity : String;
      Owner : in out Lease) return Claim_Outcome
   is
      Identity : Files.Types.UString;
      Current  : Boolean;
      Retiring : Boolean;
      Valid    : Boolean;
      Read_Error : Boolean;
      Owner_Token : Files.Types.UString;
   begin
      Read_Marker (Directory, Identity, Owner_Token, Current, Retiring, Valid, Read_Error);
      if Read_Error then
         return Claim_Error;
      end if;
      if Held (Owner)
        or else not Valid
        or else To_String (Identity) /= Expected_Identity
      then
         return Claim_Refused;
      end if;
      if not Current then
         --  Earlier marker formats do not bind the lease inode. A live owner
         --  may still hold a lock on an unlinked predecessor.
         return Claim_Unrecoverable;
      end if;
      declare
         Lease_Path : constant String := Hostkit.Fs.Join (Directory, Lease_Name);
      begin
         --  Not surely there (gone, or the host will not say) is as unsafe
         --  as gone: either way no second lease is made.
         if Current
           and then not Files.IO.Fs_Primitives.File_Exists (Lease_Path)
           and then not Hostkit.Fs.Is_Link (Lease_Path)
         then
            --  The owner might still hold a lock on an unlinked lease inode.
            --  Do not create a second lease and clean a potentially live job.
            --  A partial owned-tree deletion retains its lease until last;
            --  unexpected external removal is a terminal unsafe condition.
            return Claim_Unrecoverable;
         end if;
         declare
            Outcome : constant Claim_Outcome := Claim_Lease (Lease_Path, Owner);
         begin
            if Outcome /= Claim_Acquired then
               --  A previously present lease may have been removed or
               --  replaced between inspection and open. Neither case proves
               --  that the original owner has stopped.
               return (if Outcome = Claim_Refused then Claim_Unrecoverable else Outcome);
            end if;
         end;
         if Lease_Token (Owner.Handle) /= To_String (Owner_Token) then
            Release (Owner);
            return Claim_Unrecoverable;
         end if;
         Owner.Directory := To_Unbounded_String (Directory);
         Owner.Identity := Identity;
         return Claim_Acquired;
      end;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Transports");
         Release (Owner);
         return Claim_Error;
   end Claim_Abandoned;

   function Claim_Incomplete
     (Directory   : String;
      Identity    : out Files.Types.UString;
      Owner       : in out Lease;
      Minimum_Age : Duration := 1.0) return Claim_Outcome
   is
      Marker_Path  : constant String := Hostkit.Fs.Join (Directory, Marker_Name);
      Marker_Temp  : constant String := Marker_Path & ".tmp";
      Witness_Name : constant String := Witness_Path (Directory);
      Protocol_Error : Boolean := False;

      function Protocol_Only return Boolean is
         Only_Protocol : Boolean := True;

         procedure Check (Name : String; Stop : in out Boolean) is
         begin
            if Name not in Lease_Name | Marker_Name & ".tmp"
              and then not Files.Text_Basics.Starts_With (Name, Lease_Temporary_Prefix)
            then
               Only_Protocol := False;
               Stop := True;
            end if;
         end Check;
      begin
         Files.IO.Fs_Primitives.For_Each_Name (Directory, Check'Access);
         return Only_Protocol;
      exception
         when Failure : others =>
            Files.Diagnostics.Note (Failure, "Files.Jobs.Transports");
            Protocol_Error := True;
            return False;
      end Protocol_Only;
   begin
      Identity := Null_Unbounded_String;
      if Held (Owner)
        or else not Is_Transport_Path (Directory)
        or else Hostkit.Fs.Is_Link (Directory)
        or else not Files.IO.Fs_Primitives.Directory_Exists (Directory)
        or else (not Files.IO.Fs_Primitives.Entry_Is_Absent (Marker_Temp)
          and then (Hostkit.Fs.Is_Link (Marker_Temp)
            or else not Files.IO.Fs_Primitives.File_Exists (Marker_Temp)))
      then
         return Claim_Refused;
      end if;
      --  A marker that may be there (the host will not say) defers too.
      if not Files.IO.Fs_Primitives.Entry_Is_Absent (Marker_Path) then
         return Claim_Deferred;
      end if;

      --  Without this version's witness nothing here can be proven ours:
      --  a non-protocol payload is refused, anything else is unproven.
      if not Files.IO.Fs_Primitives.File_Exists (Witness_Name) then
         if not Protocol_Only then
            return (if Protocol_Error then Claim_Error else Claim_Refused);
         end if;
         return Claim_Unrecoverable;
      end if;
      --  The witness is claimed before the contents are judged: a creator
      --  still holds it, and mid-Create the folder holds a lease being made
      --  (Hostkit's temporary), which is the creator's, not a payload.
      declare
         Outcome : constant Claim_Outcome := Claim_Lease (Witness_Name, Owner);
      begin
         if Outcome = Claim_Busy then
            return Claim_Deferred;
         elsif Outcome /= Claim_Acquired then
            return Outcome;
         end if;
      end;
      if not Files.IO.Fs_Primitives.Entry_Is_Absent (Marker_Path) then
         Release (Owner);
         return Claim_Deferred;
      end if;
      if not Hostkit.Lease_Files.Path_Matches (Owner.Handle, Witness_Name)
        or else not Protocol_Only
      then
         Release (Owner);
         return (if Protocol_Error then Claim_Error else Claim_Refused);
      end if;
      if Witness_State (Owner.Handle) /= Preparing then
         Release (Owner);
         return Claim_Unrecoverable;
      end if;
      Identity := To_Unbounded_String (Files.File_Identities.Token (Directory));
      if Length (Identity) = 0 then
         --  The witness proves that this version began creating a transport,
         --  but it does not identify the directory currently occupying the
         --  pathname.  Without a directory identity, guarded removal cannot
         --  distinguish the interrupted transport from a replacement.
         Release (Owner);
         return Claim_Unrecoverable;
      end if;
      declare
         Now : constant Ada.Calendar.Time := Ada.Calendar.Clock;
         Modified : constant Ada.Calendar.Time :=
           Files.IO.Fs_Primitives.Modification_Time (Directory);
      begin
         if Modified <= Now
           and then not Files.Timing.Elapsed (Now, Modified, Minimum_Age)
         then
            Release (Owner);
            Identity := Null_Unbounded_String;
            return Claim_Deferred;
         end if;
      end;
      Owner.Directory := To_Unbounded_String (Directory);
      Owner.Identity := Identity;
      return Claim_Acquired;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Jobs.Transports");
         Release (Owner);
         Identity := Null_Unbounded_String;
         return Claim_Error;
   end Claim_Incomplete;

   procedure Scavenge_Witnesses is
      Temp : constant String := Hostkit.Fs.Temp_Directory;

      procedure Check (Name : String; Stop : in out Boolean) is
         pragma Unreferenced (Stop);
      begin
         if Is_Token_Name (Name, Witness_Prefix) then
            declare
               Directory : constant String := Hostkit.Fs.Join
                 (Temp, Transport_Prefix & Name (Name'First + Witness_Prefix'Length .. Name'Last));
               Witness_Name : constant String := Hostkit.Fs.Join (Temp, Name);
               Owner : Lease;
            begin
               if Claim_Lease (Witness_Name, Owner) = Claim_Acquired then
                  if Files.IO.Fs_Primitives.Entry_Is_Absent (Directory)
                    or else Recorded_Identity (Directory) /= ""
                  then
                     Forget_Witness (Directory, Owner);
                  end if;
               end if;
            end;
         end if;
      end Check;
   begin
      Files.IO.Fs_Primitives.For_Each_Name (Temp, Check'Access);
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Jobs.Transports");
   end Scavenge_Witnesses;
end Files.Jobs.Transports;

with Files.Jobs.Progress;
separate (Files.File_System.Copying)
   procedure Copy_File_Bytes
     (Source_Path      : String;
      Destination_Path : String;
      Walk             : in out Copy_Walk;
      Wants_Digest     : Boolean;
      Encrypted        : Boolean;
      State            : in out Node_State)
   is
      Track_Hard_Link     : Boolean renames State.Track_Hard_Link;
      Copied_Bytes_Digest : Files.Types.UString renames State.Copied_Digest;
      use Ada.Streams;
      use type GNAT.OS_Lib.File_Descriptor;
      Input_Descriptor : GNAT.OS_Lib.File_Descriptor :=
        GNAT.OS_Lib.Invalid_FD;
      Output : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Buffer : Stream_Element_Array (1 .. Files.Types.IO_Chunk_Bytes);
      Last   : Stream_Element_Offset;
      Next   : Stream_Element_Offset;
      Bytes_Read : Integer;
      Wrote  : Integer;
      Closed : Boolean;
      Sparse : Boolean := False;
      Digest_Context : CryptoLib.Hashes.SHA256_Context;
      Digest : CryptoLib.Hashes.SHA256_Digest;
      Digests : constant Boolean := Wants_Digest or else Track_Hard_Link or else Walk.Checked;

      --  Count Bytes_Read more: a checked copy's bytes count half as they are
      --  written and half as they are read back, so the whole of it counts once.
      procedure Count (Read_Back : Boolean) is
         Half : constant Natural := Bytes_Read / 2;
      begin
         Files.Jobs.Progress.Note_Copied
           (if not Walk.Checked then Bytes_Read elsif Read_Back then Bytes_Read - Half else Half);
      end Count;

      --  Read the copy back from the device and compare it with what was read
      --  of the source. One that differs, or cannot be read, fails the copy.
      procedure Check_Copy is
         use type CryptoLib.Hashes.SHA256_Digest;
         Supported : Boolean;
      begin
         Hostkit.Regular_Files.Forget_Cached (Destination_Path);
         Input_Descriptor := Hostkit.Regular_Files.Open_Read (Destination_Path, False, Supported);
         pragma Unreferenced (Supported);
         if Input_Descriptor = GNAT.OS_Lib.Invalid_FD then
            Files.IO.Errors.Note_Differs;
            raise Ada.Directories.Use_Error;
         end if;
         CryptoLib.Hashes.Initialize_SHA256 (Digest_Context);
         loop
            Check_Cancelled (Walk);
            Bytes_Read := GNAT.OS_Lib.Read (Input_Descriptor, Buffer'Address, Integer (Buffer'Length));
            exit when Bytes_Read <= 0;
            CryptoLib.Hashes.Update
              (Digest_Context, Buffer (Buffer'First .. Buffer'First + Stream_Element_Offset (Bytes_Read) - 1));
            Count (Read_Back => True);
         end loop;
         GNAT.OS_Lib.Close (Input_Descriptor);
         Input_Descriptor := GNAT.OS_Lib.Invalid_FD;
         if Bytes_Read < 0 or else CryptoLib.Hashes.Finalize (Digest_Context) /= Digest then
            Files.IO.Errors.Note_Differs;
            raise Ada.Directories.Use_Error;
         end if;
      end Check_Copy;

      procedure Copy_Buffer (Buffer_Last : Stream_Element_Offset) is
      begin
         if Digests
           and then Buffer_Last >= Buffer'First
         then
            CryptoLib.Hashes.Update
              (Digest_Context, Buffer (Buffer'First .. Buffer_Last));
         end if;
         Next := Buffer'First;
         if Buffer_Last >= Buffer'First
           and then
             (for all Index in Buffer'First .. Buffer_Last =>
                Buffer (Index) = 0)
           and then Hostkit.Regular_Files.Skip_Zeros
             (Output, Integer (Buffer_Last - Buffer'First + 1))
         then
            Sparse := True;
            Next := Buffer_Last + 1;
         end if;
         while Next <= Buffer_Last loop
            Wrote := GNAT.OS_Lib.Write
              (Output, Buffer (Next)'Address,
               Integer (Buffer_Last - Next + 1));
            if Wrote <= 0 then
               Files.IO.Errors.Capture;
               raise Ada.Directories.Use_Error;
            end if;
            Next := Next + Stream_Element_Offset (Wrote);
         end loop;
      end Copy_Buffer;
   begin
      Copied_Bytes_Digest := Null_Unbounded_String;
      if Digests then
         CryptoLib.Hashes.Initialize_SHA256 (Digest_Context);
      end if;
      declare
         Supported : Boolean;
      begin
         Input_Descriptor := Hostkit.Regular_Files.Open_Read
           (Source_Path, False, Supported);
         pragma Unreferenced (Supported);
         --  Refused a link or a non-regular entry, or failed to open: no
         --  pathname open instead, which would reopen the race it guards.
         if Input_Descriptor = GNAT.OS_Lib.Invalid_FD then
            Files.IO.Errors.Capture;
            raise Ada.Directories.Use_Error;
         end if;
      end;
      --  0666 less the creation mask, as GNAT's Create_New_File makes it.
      Output := Hostkit.Regular_Files.Create_New (Destination_Path, 8#666#, Encrypted);
      if Output = GNAT.OS_Lib.Invalid_FD then
         Files.IO.Errors.Capture;
         raise Ada.Directories.Use_Error;
      end if;
      State.Owned := True;
      loop
         Check_Cancelled (Walk);
         Bytes_Read := GNAT.OS_Lib.Read
           (Input_Descriptor, Buffer'Address, Integer (Buffer'Length));
         if Bytes_Read < 0 then
            Files.IO.Errors.Capture;
            raise Ada.Directories.Use_Error;
         end if;
         exit when Bytes_Read = 0;
         Last := Buffer'First + Stream_Element_Offset (Bytes_Read) - 1;
         Copy_Buffer (Last);
         Count (Read_Back => False);
         declare
            Hook : constant Copy_Hook := During_Byte_Copy;
         begin
            if Hook /= null then
               Hook (Destination_Path);
            end if;
         end;
      end loop;
      GNAT.OS_Lib.Close (Input_Descriptor);
      Input_Descriptor := GNAT.OS_Lib.Invalid_FD;
      --  No reason left over from an earlier call: a flush or sync that
      --  fails without setting errno records nothing stale.
      Files.IO.Errors.Clear_Os_Error;
      if Sparse and then not Hostkit.Regular_Files.Finish_Sparse (Output) then
         Files.IO.Errors.Capture;
         raise Ada.Directories.Use_Error;
      end if;
      --  Through the descriptor that wrote it, before its metadata is set:
      --  no reopening, which a read-only copy would refuse on Windows.
      Files.IO.Errors.Clear_Os_Error;
      if (Walk.Durable or else Walk.Checked)
        and then Hostkit.Durability."=" (Files.IO.Durability.Sync_Descriptor (Integer (Output), Destination_Path),
                                          Hostkit.Durability.Failed)
      then
         Files.IO.Errors.Capture;
         raise Ada.Directories.Use_Error;
      end if;
      GNAT.OS_Lib.Close (Output, Closed);
      Output := GNAT.OS_Lib.Invalid_FD;
      if not Closed then
         --  A network or quota-limited filesystem may report a full disk
         --  only here.
         Files.IO.Errors.Capture;
         raise Ada.Directories.Use_Error;
      end if;
      if Digests then
         Digest := CryptoLib.Hashes.Finalize (Digest_Context);
         Copied_Bytes_Digest := To_Unbounded_String (Files.File_System.Digests.Hex (Digest));
         if Wants_Digest then
            Walk.Root_Digest := Copied_Bytes_Digest;
         end if;
         if Walk.Checked then
            Check_Copy;
         end if;
      end if;
      Check_Cancelled (Walk);
   exception
      when others =>
         if Input_Descriptor /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (Input_Descriptor);
         end if;
         if Output /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (Output);
         end if;
         raise;
   end Copy_File_Bytes;

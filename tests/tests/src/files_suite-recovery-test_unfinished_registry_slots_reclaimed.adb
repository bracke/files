with Ada.Calendar.Formatting;
with Files.File_System.Recovery_Registry;
with Files.IO.Durability.Testing;
with Files.Protocol_Names;
with Files_Suite.Support.Guards;
with GNAT.OS_Lib;
with Files.File_Identities;
with Hostkit.Metadata;
separate (Files_Suite.Recovery)
   --  What a Register or a Preserve stopped part way leaves is found again
   --  and goes: a failed Register leaves no slot and its Preserve no stage;
   --  a slot left empty, or holding only a record cut short, is reclaimed by
   --  the sweep (under the registry's lock no Register is writing one); and a
   --  stage registered before anything was written into it is removed once
   --  it is older than a Preserve could still be filling it, never sooner.
   --  A record whose stage is only out of reach -- its folder moved away, or
   --  now on another volume (its own unmounted) -- is kept: it is the one
   --  way back to the original the stage holds.
   procedure Test_Unfinished_Registry_Slots_Reclaimed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  The suite's main program always sets FILES_TEST_TEMP; a run without it
      --  gets a scratch one beside Root (set below), never the user's own
      --  recovery registry.
      Test_Temp : constant String := Ada.Environment_Variables.Value ("FILES_TEST_TEMP", Root & "_temp");
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Registry : constant String :=
        Join (Join (Join (Test_Temp, "data"), "files"), Files.Protocol_Names.Recovery_Index_Folder);
      Prefix   : constant String := Files.Protocol_Names.Recovery_Stage_Prefix;
      Dest     : constant String := Join (Root, "kept-in-place.txt");

      --  The recovery folders (stages, or registry slots) Directory holds.
      function Stages_In (Directory : String) return Natural is
         Search : Ada.Directories.Search_Type;
         Item   : Ada.Directories.Directory_Entry_Type;
         Count  : Natural := 0;
      begin
         if not Ada.Directories.Exists (Directory) then
            return 0;
         end if;
         Ada.Directories.Start_Search
           (Search, Directory, Prefix & "*", [Ada.Directories.Directory => True, others => False]);
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Item);
            Count := Count + 1;
         end loop;
         Ada.Directories.End_Search (Search);
         return Count;
      end Stages_In;

      --  A registry slot named Number holding Bytes as its record ("" for
      --  none at all), and Stray beside it when not "".
      procedure Plant_Slot (Number : String; Bytes : String; Stray : String := "") is
         Slot : constant String := Join (Registry, Prefix & Number);
      begin
         Ada.Directories.Create_Path (Slot);
         if Bytes /= "" then
            Write_Binary_File (Join (Slot, Files.Protocol_Names.Recovery_Record), Bytes);
         end if;
         if Stray /= "" then
            Write_Binary_File (Join (Slot, Stray), "not the registry's");
         end if;
      end Plant_Slot;

      --  A registry slot named Number whose whole record names Payload, its
      --  stage's identity Identity.
      procedure Register_Payload (Number : String; Payload : String; Identity : String := "") is
         Slot : constant String := Join (Registry, Prefix & Number);
         File : Ada.Streams.Stream_IO.File_Type;
      begin
         Ada.Directories.Create_Path (Slot);
         Ada.Streams.Stream_IO.Create
           (File, Ada.Streams.Stream_IO.Out_File, Join (Slot, Files.Protocol_Names.Recovery_Record));
         String'Output (Ada.Streams.Stream_IO.Stream (File), "files-recovery-registry-v1");
         String'Output (Ada.Streams.Stream_IO.Stream (File), Payload);
         String'Output (Ada.Streams.Stream_IO.Stream (File), Identity);
         Ada.Streams.Stream_IO.Close (File);
      end Register_Payload;

      --  A registry slot named Number whose record a write stopped in: its
      --  header whole, the payload path after it cut off part way.
      procedure Plant_Cut_Short (Number : String) is
         Slot : constant String := Join (Registry, Prefix & Number);
         File : Ada.Streams.Stream_IO.File_Type;
      begin
         Ada.Directories.Create_Path (Slot);
         Ada.Streams.Stream_IO.Create
           (File, Ada.Streams.Stream_IO.Out_File, Join (Slot, Files.Protocol_Names.Recovery_Record));
         String'Output (Ada.Streams.Stream_IO.Stream (File), "files-recovery-registry-v1");
         Integer'Write (Ada.Streams.Stream_IO.Stream (File), 1);
         Integer'Write (Ada.Streams.Stream_IO.Stream (File), 40);
         String'Write (Ada.Streams.Stream_IO.Stream (File), "/cut");
         Ada.Streams.Stream_IO.Close (File);
      end Plant_Cut_Short;

      --  Whether the registry slot named Number is there.
      function Slot_Exists (Number : String) return Boolean is
        (Ada.Directories.Exists (Join (Registry, Prefix & Number)));

      Before : Natural;
      Result : Files.File_System.Mutation_Result;
      Backup : Files.Types.UString;
   begin
      if not Ada.Environment_Variables.Exists ("FILES_TEST_TEMP") then
         Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_TEMP");
         Ada.Environment_Variables.Set ("FILES_TEST_TEMP", Test_Temp);
      end if;
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      --  A native backend keeps a replaced original in a private recovery folder.
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "windows");
      Reset_Root;
      Files.File_System.Recovery_Registry.Sweep_Recovery_Registry;

      --  A Register whose record cannot be made durable: the Preserve fails,
      --  the original stays, and neither its stage nor its slot is left.
      Write_Binary_File (Dest, "original");
      Before := Stages_In (Registry);
      Files.IO.Durability.Testing.Fail_Syncs_Ending_With ("/" & Files.Protocol_Names.Recovery_Record);
      begin
         Result := Files.File_System.Recovery_Registry.Preserve_For_Replace (Dest, Backup);
         Files.IO.Durability.Testing.Clear;
      exception
         when others =>
            Files.IO.Durability.Testing.Clear;
            raise;
      end;
      Assert (not Result.Success, "a Preserve whose registration fails fails");
      Assert (File_Has_Bytes (Dest, "original"), "the original stays where it was");
      Files_Suite.Support.Assert_Equal (Stages_In (Root), 0, "the failed Preserve leaves no stage beside it");
      Files_Suite.Support.Assert_Equal (Stages_In (Registry), Before, "the failed Register leaves no slot");

      --  Slots a Register stopped in: empty, a record never written, one cut
      --  short. And one that holds something else besides, which is kept.
      Plant_Slot ("9990", "");
      Plant_Slot ("9991", " ");
      Plant_Cut_Short ("9992");
      Plant_Slot ("9993", " ", Stray => "unrelated");
      Files.File_System.Recovery_Registry.Sweep_Recovery_Registry;
      Assert (not Slot_Exists ("9990"), "an empty slot is reclaimed");
      Assert (not Slot_Exists ("9991"), "a slot whose record holds too little to read is reclaimed");
      Assert (not Slot_Exists ("9992"), "a slot whose record was cut short is reclaimed");
      Assert (Slot_Exists ("9993"), "a slot holding anything but its record is left alone");
      Ada.Directories.Delete_Tree (Join (Registry, Prefix & "9993"));

      --  Stages a Preserve registered and stopped in before writing its
      --  owner record: a young one may still be being filled and stays; one
      --  older than Unfilled_Stage_Grace goes, with its record.
      declare
         use type Ada.Calendar.Time;
         Young : constant String := Join (Root, Prefix & "55");
         Old   : constant String := Join (Root, Prefix & "56");
         Earlier : constant Ada.Calendar.Time := Ada.Calendar.Clock - 21_600.0;
         Year  : Ada.Calendar.Year_Number;
         Month : Ada.Calendar.Month_Number;
         Day   : Ada.Calendar.Day_Number;
         Hour  : Ada.Calendar.Formatting.Hour_Number;
         Minute : Ada.Calendar.Formatting.Minute_Number;
         Second : Ada.Calendar.Formatting.Second_Number;
         Sub_Second : Ada.Calendar.Formatting.Second_Duration;
      begin
         Ada.Directories.Create_Path (Young);
         Ada.Directories.Create_Path (Old);
         Write_Binary_File (Join (Old, Files.Protocol_Names.Recovery_Original), "half written");
         Register_Payload ("9994", Join (Young, Files.Protocol_Names.Stage_Payload));
         Register_Payload ("9995", Join (Old, Files.Protocol_Names.Stage_Payload));
         --  In UTC, as GNAT.OS_Lib.GM_Time_Of reads it.
         Ada.Calendar.Formatting.Split (Earlier, Year, Month, Day, Hour, Minute, Second, Sub_Second, Time_Zone => 0);
         GNAT.OS_Lib.Set_File_Last_Modify_Time_Stamp
           (Old, GNAT.OS_Lib.GM_Time_Of (Year, Month, Day, Hour, Minute, Second));
         Files.File_System.Recovery_Registry.Sweep_Recovery_Registry;
         Assert (Ada.Directories.Exists (Young) and then Slot_Exists ("9994"),
                 "a registered stage still young enough to be filling is left alone, record and all");
         Assert (not Ada.Directories.Exists (Old), "a registered stage abandoned before its owner record goes");
         Assert (not Slot_Exists ("9995"), "and its record with it");
         Ada.Directories.Delete_Tree (Young);
         Ada.Directories.Delete_Tree (Join (Registry, Prefix & "9994"));
      end;

      --  Records whose stage is absent. Under a folder that is there, on the
      --  volume the stage was made on, it is gone: reclaimed. Under a folder
      --  moved away, or one now on another volume, it is only out of reach:
      --  kept.
      declare
         use type Hostkit.Metadata.Identity_Field;
         Here       : Hostkit.Metadata.Entry_Identity;
         Elsewhere  : Hostkit.Metadata.Entry_Identity;
         Same_Token : constant String := Files.File_Identities.Token (Root);
         Moved_Away : constant String := Join (Root, "moved-away");
      begin
         Assert (Files.File_Identities.Parse (Same_Token, Here), "the test root has an identity");
         Elsewhere := Here;
         Elsewhere.Volume := Here.Volume + 1;
         Register_Payload
           ("9996", Join (Join (Root, Prefix & "60"), Files.Protocol_Names.Stage_Payload), Same_Token);
         Register_Payload
           ("9997", Join (Join (Moved_Away, Prefix & "61"), Files.Protocol_Names.Stage_Payload), Same_Token);
         Register_Payload
           ("9998", Join (Join (Root, Prefix & "62"), Files.Protocol_Names.Stage_Payload),
            Files.File_Identities.Image (Elsewhere));
         Files.File_System.Recovery_Registry.Sweep_Recovery_Registry;
         Assert (not Slot_Exists ("9996"), "a stage gone from its folder, on its own volume, leaves no record");
         Assert (Slot_Exists ("9997"), "a stage whose folder moved away keeps its record");
         Assert (Slot_Exists ("9998"), "a stage whose folder is now on another volume keeps its record");
         Ada.Directories.Delete_Tree (Join (Registry, Prefix & "9997"));
         Ada.Directories.Delete_Tree (Join (Registry, Prefix & "9998"));
      end;
   end Test_Unfinished_Registry_Slots_Reclaimed;

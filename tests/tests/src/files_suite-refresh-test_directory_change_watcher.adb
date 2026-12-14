with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
separate (Files_Suite.Refresh)
   procedure Test_Directory_Change_Watcher (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.File_System_Types.Directory_Signature;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Before   : Files.File_System_Types.Directory_Signature;
      Change   : Files.File_System.Directory_Change_Result;
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Routed   : Files.Controller.Controller_Result;
   begin
      Reset_Root;
      declare
         First_Empty  : constant String := Join (Root, "signature-empty-a");
         Second_Empty : constant String := Join (Root, "signature-empty-b");
      begin
         Ada.Directories.Create_Directory (First_Empty);
         Ada.Directories.Create_Directory (Second_Empty);
         Before := Files.File_System.Directory_State (First_Empty);
         Change := Files.File_System.Detect_Directory_Change
           (Before, Second_Empty);
         Assert
           (Change.Changed
            and then Change.Before_State.Path /= Change.After_State.Path,
            "directory signatures from different empty roots never compare unchanged");
         Ada.Directories.Delete_Directory (First_Empty);
         Ada.Directories.Delete_Directory (Second_Empty);
      end;
      Ada.Directories.Create_Path (Join (Root, "search"));
      Ada.Directories.Create_Path (Join (Join (Root, "search"), "nested"));
      Write_File (Join (Join (Root, "search"), "alpha-match.txt"), "alpha");
      Write_File (Join (Join (Join (Root, "search"), "nested"), "beta-match.txt"), "beta");
      Write_File (Join (Join (Root, "search"), "skip.txt"), "skip");

      Before := Files.File_System.Directory_State (Join (Root, "search"));
      Write_File (Join (Join (Root, "search"), "new-file.txt"), "new");
      Change := Files.File_System.Detect_Directory_Change (Before, Join (Root, "search"));
      Assert (Change.Changed, "polling directory watcher detects added entries");
      Files_Suite.Support.Assert_Equal
        (Change.After_State.Entry_Count,
         Before.Entry_Count + 1,
         "directory watcher reports updated entry count");

      Load := Files_Suite.Listings.Load_Directory (Join (Root, "search"), Settings);
      Files.Model.Initialize (Model, Join (Root, "search"), Load.Items, Root);
      Files.Model.Set_Directory_Signature
        (Model,
         Files.File_System.Directory_State (Join (Root, "search")));
      Routed.Operation := Files.Operations.Refresh_If_Changed (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "unchanged directory watcher refresh succeeds");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         4,
         "unchanged watcher refresh keeps loaded item count");
      Write_File (Join (Join (Root, "search"), "watched-add.txt"), "watch");
      Routed.Operation := Files.Operations.Refresh_If_Changed (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "changed directory watcher refresh succeeds");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         5,
         "changed watcher refresh reloads new directory items");
      Before := Files.File_System.Directory_State (Join (Root, "search"));
      Ada.Directories.Delete_File (Join (Join (Root, "search"), "skip.txt"));
      Write_File (Join (Join (Root, "search"), "same-count-replacement.txt"), "replacement");
      Change := Files.File_System.Detect_Directory_Change (Before, Join (Root, "search"));
      Assert (Change.Changed, "directory watcher detects same-count replacement");
      Files_Suite.Support.Assert_Equal
        (Change.After_State.Entry_Count,
         Before.Entry_Count,
         "same-count replacement keeps directory entry count stable");
      Assert
        (Change.After_State.Entry_State_Checksum /= Before.Entry_State_Checksum,
         "same-count replacement changes directory entry checksum");
      Files.Model.Set_Directory_Signature (Model, Before);
      Routed.Operation := Files.Operations.Refresh_If_Changed (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "same-count watcher refresh succeeds");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         5,
         "same-count watcher refresh keeps replacement entry count");

      --  Changes that leave the name, the count, the size and the newest
      --  modification time alone: a chmod, and a same-size rewrite that puts
      --  the old modification time back (cp -p, rsync -t). The listing shows
      --  permissions and contents, so both must read as changed.
      declare
         Target : constant String := Join (Join (Root, "search"), "alpha-match.txt");
         Stamp  : constant Long_Long_Integer := 1_600_000_000;

         --  Do Act until Target's change time moves past what it was when
         --  the state was taken: a host stamps a change from a clock that
         --  ticks (15.6 ms on Windows, a second on some file systems), and
         --  one made within the same tick could not show. Bounded: a host
         --  that keeps no change time is waited on no longer than that.
         --  Moved says whether the change time did move: a host keeping
         --  none cannot show the change, and the check is skipped, said so.
         procedure Change_Visibly (Act : not null access procedure; Moved : out Boolean) is
            use type Hostkit.Metadata.Identity_Field;
            Was : constant Hostkit.Metadata.Entry_Revision := Hostkit.Metadata.Entry_Revision_Of (Target);
            Now : Hostkit.Metadata.Entry_Revision;
         begin
            Moved := False;
            --  Act may change nothing once done (a chmod to the mode the file
            --  has now), so done within the tick of Was it could never show:
            --  wait out a tick first.
            delay 0.05;
            for Attempt in 1 .. 300 loop
               Act.all;
               Now := Hostkit.Metadata.Entry_Revision_Of (Target);
               Moved := Now.Changed_Seconds /= Was.Changed_Seconds
                 or else Now.Changed_Nanoseconds /= Was.Changed_Nanoseconds;
               exit when Moved;
               delay 0.01;
            end loop;
         end Change_Visibly;

         Moved : Boolean;

         procedure Skip_Unchanged is
         begin
            Files_Suite.Support.Skip
              ("Test_Directory_Change_Watcher", "the host kept no change time for a metadata-only change");
         end Skip_Unchanged;

         --  A mode the file does not have already: on Windows a file in the
         --  temporary folder can read as 600 from what it inherits.
         New_Mode : Natural := 0;

         procedure Change_Mode is
         begin
            Assert (Hostkit.Metadata.Set_Permissions (Target, New_Mode), "the test can change a mode");
         end Change_Mode;

         procedure Rewrite_Keeping_Time is
         begin
            Write_File (Target, "ALPHA");
            Assert (Hostkit.Metadata.Set_File_Times (Target, Stamp, Stamp), "the old time is put back");
         end Rewrite_Keeping_Time;
      begin
         Assert (Hostkit.Metadata.Set_File_Times (Target, Stamp, Stamp), "the test can set a file's times");
         if Hostkit.Metadata.Permissions_Supported then
            Before := Files.File_System.Directory_State (Join (Root, "search"));
            New_Mode := (if Mode_Of (Target) = 8#600# then 8#644# else 8#600#);
            Change_Visibly (Change_Mode'Access, Moved);
            if Moved then
               Change := Files.File_System.Detect_Directory_Change (Before, Join (Root, "search"));
               Assert (Change.Changed, "a chmod alone is a change, to mode " & Natural'Image (Mode_Of (Target)));
            else
               Skip_Unchanged;
            end if;
         end if;
         Before := Files.File_System.Directory_State (Join (Root, "search"));
         Change_Visibly (Rewrite_Keeping_Time'Access, Moved);
         if Moved then
            Change := Files.File_System.Detect_Directory_Change (Before, Join (Root, "search"));
            Assert (Change.Changed, "a same-size rewrite keeping the old modification time is a change");
         else
            Skip_Unchanged;
         end if;
      end;

      --  A listing the UI waits on takes the signature in the same pass, so
      --  it agrees with a separate read of the unchanged folder -- hidden
      --  entries included, though the listing leaves them out.
      Write_File (Join (Join (Root, "search"), ".hidden"), "h");
      Load := Files_Suite.Listings.Load_Directory_Deferring_Thumbnails (Join (Root, "search"), Settings);
      Assert (Load.Signature = Files.File_System.Directory_State (Join (Root, "search")),
              "the listing's own signature is the folder's signature");
      Assert (not Files.File_System.Detect_Directory_Change (Load.Signature, Join (Root, "search")).Changed,
              "so a watch comparing with it sees no change");
      Write_File (Join (Join (Root, "search"), "later.txt"), "late");
      Assert (Files.File_System.Detect_Directory_Change (Load.Signature, Join (Root, "search")).Changed,
              "and a file made after the listing is a change");
   end Test_Directory_Change_Watcher;

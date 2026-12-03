with Files.Operations.Metadata.Testing;
with Files.Operations.Metadata;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.File_System.Permissions;
with Hostkit.Metadata;
separate (Files_Suite.Operations)
   procedure Test_Set_Ownership_Denied (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Account_Id;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Target   : constant String := Join (Root, "denied.txt");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Operation_Results.Operation_Result;
      Uid, Gid : Files.Types.Account_Id := 0;
      Avail    : Boolean := False;
   begin
      if not Files.File_System.Permissions.Supports_Ownership then
         Files_Suite.Support.Skip ("Test_Set_Ownership_Denied", "this host has no POSIX owner and group to change");
         return;
      end if;

      Reset_Root;
      Write_File (Target, "deny me");
      Hostkit.Metadata.File_Ownership (Target, Uid, Gid, Avail);
      Assert (Avail, "ownership of the temp file is readable");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Select_Name (Model, "denied.txt");

      --  Give the file to root. A process not running as root (the file it
      --  just made is its own) is refused with error.ownership.denied and
      --  changes nothing; one running as root (a container) is allowed, and
      --  the file then belongs to root.
      Result := Files.Operations.Metadata.Testing.Set_Ownership_For (Model, 0, 0, Settings);
      if Uid = 0 then
         Files_Suite.Support.Assert_Equal
           (Result.Status, Files.Operation_Results.Operation_Success, "running as root, a chown to root succeeds");
         declare
            Now_Uid, Now_Gid : Files.Types.Account_Id := 1;
            Now_Avail        : Boolean := False;
         begin
            Hostkit.Metadata.File_Ownership (Target, Now_Uid, Now_Gid, Now_Avail);
            Assert (Now_Avail and then Now_Uid = 0 and then Now_Gid = 0, "and the file then belongs to root");
         end;
      else
         Files_Suite.Support.Assert_Equal
           (Result.Status,
            Files.Operation_Results.Operation_Failed,
            "chown to a different owner reports a failure");
         Files_Suite.Support.Assert_Equal
           (To_String (Result.Error_Key),
            "error.ownership.denied",
            "chown denial surfaces error.ownership.denied");
         declare
            Now_Uid, Now_Gid : Files.Types.Account_Id := 0;
            Now_Avail        : Boolean := False;
         begin
            Hostkit.Metadata.File_Ownership (Target, Now_Uid, Now_Gid, Now_Avail);
            Assert (Now_Avail, "a denied chown leaves the file ownership unchanged: ownership readable");
            Assert (Now_Uid = Uid, "a denied chown leaves the file ownership unchanged: uid");
            Assert (Now_Gid = Gid, "a denied chown leaves the file ownership unchanged: gid");
         end;
      end if;
   end Test_Set_Ownership_Denied;

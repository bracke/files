with Files.Model.Jobs;
with Files.Operations.Metadata.Testing;
with Files.Operations.Metadata;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.File_System.Permissions;
with Hostkit.Metadata;
separate (Files_Suite.Operations)
   procedure Test_Set_Ownership_Identity_And_Undo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Account_Id;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Target   : constant String := Join (Root, "ownable.txt");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Operation_Results.Operation_Result;
      Uid, Gid : Files.Types.Account_Id := 0;
      Avail    : Boolean := False;
   begin
      if not Files.File_System.Permissions.Supports_Ownership then
         Files_Suite.Support.Skip
           ("Test_Set_Ownership_Identity_And_Undo", "this host has no POSIX owner and group to change");
         return;
      end if;

      Reset_Root;
      Write_File (Target, "own me");
      Hostkit.Metadata.File_Ownership (Target, Uid, Gid, Avail);
      Assert (Avail, "ownership of the temp file is readable");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "ownable.txt");

      --  Setting ownership to the file's OWN uid/gid is permitted even for a
      --  non-root process, so this exercises the primitive and undo plumbing.
      Result := Files.Operations.Metadata.Testing.Set_Ownership_For (Model, Uid, Gid, Settings);
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Operation_Results.Operation_Success,
         "identity chown to the file's own owner succeeds");
      Assert
        (Files.Model.Testing.Undo_Kind_Of (Model) = Files.Undo.History.Undo_Set_Ownership,
         "set-ownership records an ownership undo");

      declare
         Payload : constant String :=
           To_String
             (Files.Model.History.Undo_Entries (Model).Last_Element.Items.First_Element.To);
         First_Separator : constant Natural :=
           Ada.Strings.Fixed.Index
             (Payload, String'(1 => Ada.Characters.Latin_1.NUL));
         Second_Separator : constant Natural :=
           (if First_Separator = 0
            then 0
            else Ada.Strings.Fixed.Index
              (Payload,
               String'(1 => Ada.Characters.Latin_1.NUL),
               From => First_Separator + 1));
      begin
         Assert
           (First_Separator > 0 and then Second_Separator > First_Separator,
            "ownership history retains names for a later helper process");
      end;

      Result := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal (Result.Status, Files.Operation_Results.Operation_Success,
                                        "undo of chown succeeds");
      Assert (not Files.Model.History.Undo_Available (Model), "undo record is cleared after chown undo");

      declare
         New_Uid, New_Gid : Files.Types.Account_Id := 0;
         Now_Avail        : Boolean := False;
      begin
         Hostkit.Metadata.File_Ownership (Target, New_Uid, New_Gid, Now_Avail);
         Assert (Now_Avail, "ownership is unchanged after identity chown and undo: ownership readable");
         Assert (New_Uid = Uid, "ownership is unchanged after identity chown and undo: uid");
         Assert (New_Gid = Gid, "ownership is unchanged after identity chown and undo: gid");
      end;
   end Test_Set_Ownership_Identity_And_Undo;

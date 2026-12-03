with Ada.Calendar;
with Files.Model.Creation;
with Files.Model.Info_Pane;
with Files.Model.Status_Samples;
with Files.Operations.Metadata;
with Files.Rendering;
with Files.File_Types;
with Files_Suite.Listings;
separate (Files_Suite.History)
   --  The info pane offers a permission editor exactly when the operation
   --  it runs would accept the edit (both ask Model.Selection.
   --  Metadata_Editable): for one real item it does both, and for the
   --  temporary row of a file being created neither.
   procedure Test_Info_Editors_Offer_What_Operations_Accept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Target   : constant String := Join (Root, "offered.txt");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;

      --  Whether the pane offers the editor, and whether toggling a bit is
      --  accepted (put back at once when it is).
      procedure Check (Label : String; Wanted : Boolean) is
         Offered  : constant Boolean := Files.Rendering.Build_Snapshot (Model, Settings).Permissions_Editable;
         Accepted : constant Boolean :=
           Files.Operations.Metadata.Toggle_Permission_Bit (Model, 8, Settings).Status
             = Files.Operation_Results.Operation_Success;
      begin
         Assert (Offered = Wanted, Label & ": the pane offers the editor" & (if Wanted then "" else " not"));
         Assert (Accepted = Offered, Label & ": the operation accepts the edit exactly when the pane offers it");
         if Accepted then
            Select_Name (Model, "offered.txt");
            Assert
              (Files.Operations.Metadata.Toggle_Permission_Bit (Model, 8, Settings).Status
                 = Files.Operation_Results.Operation_Success,
               Label & ": the bit is put back");
         end if;
      end Check;
   begin
      if not Files.File_System.Permissions.Supports_Permissions then
         Files_Suite.Support.Skip
           ("Test_Info_Editors_Offer_What_Operations_Accept", "this host has no POSIX permissions to edit");
         return;
      end if;

      Reset_Root;
      Write_File (Target, "offered");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      --  As the window samples the host before any input.
      Files.Model.Status_Samples.Set_Host
        (Model,
         Trash_Available       => True,
         Permissions_Supported => Files.File_System.Permissions.Supports_Permissions,
         Ownership_Supported   => Files.File_System.Permissions.Supports_Ownership,
         Sampled               => Ada.Calendar.Clock);
      Select_Name (Model, "offered.txt");
      Files.Model.Info_Pane.Toggle_Info_Pane (Model);
      Check ("one real item", Wanted => True);

      declare
         Before : constant Natural := Mode_Of (Target);
      begin
         Files.Model.Creation.Begin_Create_File (Model, "draft.txt", Files.File_Types.Default_Classification);
         Assert (Files.Model.Selection.Includes_Temporary (Model), "the new file's temporary row is selected");
         Check ("the temporary row", Wanted => False);
         Files_Suite.Support.Assert_Equal (Mode_Of (Target), Before, "the real file is left as it was");
      end;
   end Test_Info_Editors_Offer_What_Operations_Accept;

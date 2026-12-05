with Files.Operations.Undo_Recording.Testing;
with Files.Model.Jobs;
with Files.File_System.Transfer.Testing;
with Files.File_System.Trash;
with Files.File_System.Transfer;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.File_System.Testing;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Trash)
   procedure Test_Symlink_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Target   : constant String := Join (Root, "link-target");
      Link     : constant String := Join (Root, "trash-link");
      Renamed  : constant String := Join (Root, "renamed-link");
      Trashed  : Files.Types.UString;
      Result   : Files.File_System.Mutation_Result;
      Paths    : Files.Types.String_Vectors.Vector;
      Model    : Files.Model.Window_Model;
      Step     : Files.Operation_Results.Operation_Result;
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      Write_Binary_File (Target, "target");
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Join (Root, "link-data"));
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      for Kind in 1 .. 4 loop
         if not Hostkit.Fs.Create_Link
           ((case Kind is
                when 1 => Target,
                when 2 => Join (Root, "missing-target"),
                when 3 => Files.File_System.Trash.Trash_Files_Directory,
                when others => Root), Link)
         then
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Symlink_Recovery");
            return;
         end if;
         Result := Files.File_System.Trash.Move_To_Trash (Link, Trashed);
         Assert (Result.Success and then Hostkit.Fs.Is_Link (To_String (Trashed)), "trash preserves the link itself");
         Assert (not Hostkit.Fs.Is_Link (Link), "trash removes the original link pathname");
         Assert (not Files.File_System.Trash.Move_To_Trash_Preflight (To_String (Trashed)).Success,
                 "an already-trashed link is identified by its own location");
         Result := Files.File_System.Trash.Restore_From_Trash (To_String (Trashed));
         Assert (Result.Success and then Hostkit.Fs.Is_Link (Link),
                 "restore uses the link pathname, including dangling links");
         Result := Files.File_System.Delete_Permanently (Link);
         Assert (Result.Success and then not Hostkit.Fs.Is_Link (Link), "permanent deletion removes dangling links");
         Files_Suite.Support.Assert_Equal
           (Project_Tools.Files.Read_Raw_File (Target),
            "target",
            "trashing, restoring and deleting never touch the target");
      end loop;
      if Hostkit.Fs.Create_Link (Join (Root, "missing-target"), Link) then
         declare
            Identity : constant String := Files.File_Identities.Token (Link);
            Planned : Files.File_System.Transfer.Drop_Import_Result;
            Sources : Files.Types.String_Vectors.Vector;
            Output  : constant String := Join (Root, "link-copies");
         begin
            Assert (Identity /= "", "identify a dangling link before renaming it");
            Result := Files.File_System.Rename_Item (Link, Link);
            Assert (Result.Success and then Hostkit.Fs.Is_Link (Link),
                    "a no-op rename accepts a dangling link");
            Result := Files.File_System.Rename_Item (Link, Renamed);
            Assert (Result.Success, "rename moves a dangling link without following its missing target: renamed");
            Assert
              (Hostkit.Fs.Is_Link (Renamed),
               "rename moves a dangling link without following its missing target: new link present");
            Assert
              (not Hostkit.Fs.Is_Link (Link),
               "rename moves a dangling link without following its missing target: old link gone");
            Result := Files.File_System.Rename_Item (Renamed, Link, Identity);
            Assert (Result.Success and then Hostkit.Fs.Is_Link (Link),
                    "guarded rename restores the same dangling link by identity");
            Ada.Directories.Create_Directory (Output);
            Sources.Append (To_Unbounded_String (Link));
            Planned := Files.File_System.Transfer.Plan_Drop_Import (Sources, Output);
            Assert (Planned.Success and then Planned.Plans.First_Element.Valid,
                    "drop planning accepts a dangling source link");
            Result := Files.File_System.Transfer.Testing.Execute_Drop_Import (Planned.Plans);
            Assert (Result.Success and then Hostkit.Fs.Is_Link (Join (Output, "trash-link")),
                    "a dropped dangling link is copied as a link");
            declare
               Listing : constant Files.File_System.Directory_Load_Result :=
                 Files_Suite.Listings.Load_Directory (Output, Settings);
               Single : constant Files.File_System.Item_Load_Result :=
                 Files_Suite.Listings.Load_Item (Join (Output, "trash-link"), Settings);
            begin
               Assert (Listing.Success, "folder listings show dangling links as links: listed");
               Files_Suite.Support.Assert_Equal
                 (Natural (Listing.Items.Length),
                  1,
                  "folder listings show dangling links as links: one item");
               Assert
                 (Listing.Items.First_Element.Kind = Files.Types.Symlink_Item,
                  "folder listings show dangling links as links: listed as a link");
               Assert (Single.Success and then Single.Item.Kind = Files.Types.Symlink_Item,
                       "single-item loading accepts a dangling link");
               Files_Suite.Support.Assert_Equal
                 (Files.File_System.Directory_State (Output).Entry_Count,
                  1,
                  "refresh signatures count dangling links");
            end;
            declare
               Nested : constant String := Join (Output, "nested");
               Copied : constant String := Join (Root, "copied-link-tree");
            begin
               Ada.Directories.Create_Directory (Nested);
               if not Hostkit.Fs.Create_Link ("../missing", Join (Nested, "broken")) then
                  --  The rest copies the tree this nested link is part of.
                  Files_Suite.Support.Disk.Link_Not_Made ("Test_Symlink_Recovery");
                  return;
               end if;
               Result := Files.File_System.Transfer.Testing.Copy_Tree (Output, Copied);
               Assert (Result.Success, "recursive copies preserve every nested dangling link: copied");
               Assert
                 (Hostkit.Fs.Is_Link (Join (Copied, "trash-link")),
                  "recursive copies preserve every nested dangling link: top-level link kept");
               Assert
                 (Hostkit.Fs.Is_Link (Join (Join (Copied, "nested"), "broken")),
                  "recursive copies preserve every nested dangling link: nested link kept");
               Result := Files.File_System.Delete_Permanently (Copied);
               Assert (Result.Success and then not Ada.Directories.Exists (Copied),
                       "recursive deletion removes folders containing dangling links");
               Assert (Hostkit.Fs.Is_Link (Join (Nested, "broken")),
                       "deleting the copied tree preserves the source link");
            end;
         end;
         Files.Model.Initialize (Model, Root, Files.Items.Item_Vectors.Empty_Vector, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Paths.Append (To_Unbounded_String (Link));
         Files.Operations.Undo_Recording.Testing.Record_Undo
           (Model, Files.Undo.History.Undo_Delete_Created,
            Files_Suite.Support.Models.Undo_Items (Paths), Redoable => False);
         Step := Complete_Operation
                       (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Assert (Step.Status = Files.Operation_Results.Operation_Success and then not Hostkit.Fs.Is_Link (Link),
                 "Undo removes a created dangling link");
      else
         Files_Suite.Support.Disk.Link_Not_Made ("Test_Symlink_Recovery", Files_Suite.Support.Disk.Symbolic_Link);
      end if;
   end Test_Symlink_Recovery;

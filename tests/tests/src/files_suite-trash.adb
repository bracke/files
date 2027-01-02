with Files.File_System.Transfer;
with Files_Suite.Operation_Commands;
with Files.Controller.Testing;
with Files.Operations;
with Files.Operation_Results;
with Files.Operations.Undo_Recording;
with Files.File_System.Trash;
with Files.File_System.Permissions;
with Files.Protocol_Names;
with Files.Items;
with Files.File_Identities;
with Files.Jobs.Process;
with Ada.Calendar;
with Ada.Directories;
with Ada.Environment_Variables;
with Interfaces;
with Ada.Strings;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;
with Project_Tools.Files;
with Hostkit.Host;
with Hostkit.Process;
with Files.Commands;
with Files.Controller;
with Files.File_System;
with Files.Model;
with Files.Model.Selection;
with Files.Model.History;
with Hostkit.Fs;
with Hostkit.Metadata;
with Files.Settings;
with Guikit.Input;
with Files.Types;
with Files.Undo.History;
with Files_Suite.Support;
with Files_Suite.Operations_Support;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;

package body Files_Suite.Trash is

   --  The command entry points the tests drive, by a short name.
   package Operation_Commands renames Files_Suite.Operation_Commands;

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Hostkit.Host.Kind;
   use type Files.Commands.Command_Id;
   use type Files.File_System.Trash.Trash_Backend;
   use type Files.Operation_Results.Operation_Status;
   use type Files.Types.Item_Kind;
   use Files_Suite.Support;
   use Files_Suite.Support.Models;
   use Files_Suite.Support.Disk;
   use Files_Suite.Operations_Support;

   type Trash_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Trash_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Trash_Test_Case);

   procedure Test_Restore_Keeps_Trash_Until_Synced (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Restore_Keeps_A_Replaced_Trash_Item (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Source_Verification (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Trash_Hidden (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Old_Trash_Goes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Deletion_Date (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Info_Codec_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Backend_Selection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Native_Trash_Adapters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Recycle_Bin_Trash_View (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Xdg_Trash_Move (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Name_Collisions (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Backspace_And_Encoding (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multi_Selection_Trash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Without_Location (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Nested_Trash_Preflight (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Macos_Home_Trash_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stray_Home_Trash_Stays_Freedesktop (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Volume_Trash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Finder_Volume_Trash_Needs_The_Systems_Trashes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Path_Input_Opens_Trash_View (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Path_Input_Relative_To_View (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Long_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Restore_From_Trash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Restore_From_Trash_Guards (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Restore_Checks_Trashed_Identity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_Refuses_Volume_Trash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Restore_Url_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Trash_Operation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Trash_Partial_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Trash_Undo_Safe (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Labels_Travel_Through_Trash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Recent_Trash_Undo_Refresh (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Symlink_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trash_View_Shows_Original_Names (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Undo_Trash_Already_Restored (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Trash_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("files trash");
   end Name;

   overriding procedure Register_Tests (T : in out Trash_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Recent_Trash_Undo_Refresh'Access, "Undo immediately relists a Recent item restored from trash");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Symlink_Recovery'Access, "trash, permanent delete and Undo operate on valid and dangling links");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_View_Shows_Original_Names'Access,
         "the trash view lists each payload under the name it had");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Deletion_Date'Access, "trash deletion dates format whole seconds without rounding up");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Info_Codec_Round_Trip'Access, "trash info Path= values round-trip through percent encoding");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Backend_Selection'Access,
         "the trash backend, availability and preflight follow the environment and path identity");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Native_Trash_Adapters'Access,
         "native Windows and macOS trash adapters report their support per host");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Recycle_Bin_Trash_View'Access,
         "the windows recycle bin is the trash view, restored from, undone and deleted from");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Xdg_Trash_Move'Access, "Delete moves the selected item into an owner-only XDG trash");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Name_Collisions'Access, "trash name collisions choose a suffixed name and metadata");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Backspace_And_Encoding'Access,
         "Backspace trashes too and trashinfo percent-encodes the original path");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Multi_Selection_Trash'Access,
         "multi-selection trash moves every item or, on preflight failure, none");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Without_Location'Access,
         "a trash that does not say where items went still trashes them and says Undo cannot");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Nested_Trash_Preflight'Access, "trash refuses to move a directory into its own trash");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Macos_Home_Trash_Fallback'Access, "a macOS-style ~/.Trash is used directly as a fallback");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Stray_Home_Trash_Stays_Freedesktop'Access,
         "a stray ~/.Trash outside macOS leaves the freedesktop trash in use");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Volume_Trash'Access,
         "an item on another volume goes to that volume's trash, listed, restored and deleted from there");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Finder_Volume_Trash_Needs_The_Systems_Trashes'Access,
         "with the Finder's layout, a volume's .Trashes is used only when the system made it");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Path_Input_Opens_Trash_View'Access,
         "typing the trash's path into the path bar opens the trash view");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Path_Input_Relative_To_View'Access,
         "a relative path typed into the path bar is taken from the folder on screen");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Long_Name'Access,
         "a name too long for the trash's own additions is trashed shortened and restored whole");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Restore_From_Trash'Access, "restore operation returns trashed item to original path");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Restore_From_Trash_Guards'Access,
         "restore refuses (keeping the payload) when the destination or its parent is unavailable");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Restore_Checks_Trashed_Identity'Access,
         "Undo's restore checks the trashed item's identity");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Refuses_Volume_Trash'Access,
         "A volume trash and what is in it are not trashed");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Restore_Url_Round_Trip'Access,
         "restore decodes a percent/space name back to its exact original path");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Trash_Operation'Access, "empty trash purges every trashed payload and sidecar");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Trash_Partial_Failure'Access, "empty trash removes what it can and reports partial failures");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Trash_Undo_Safe'Access,
         "undoing a restore whose emptied source is gone fails safely, in process and in a window");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Labels_Travel_Through_Trash'Access,
         "a trashed file's label goes into the trash with it, comes back on restore, and goes with Empty Trash");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Undo_Trash_Already_Restored'Access,
         "Undo of a trash whose item is already back succeeds");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Restore_Keeps_Trash_Until_Synced'Access,
         "a restore across devices keeps the trash's copy until the restored one is synced");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Restore_Keeps_A_Replaced_Trash_Item'Access,
         "a restore across devices removes only the item it copied, not one trashed under its name since");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Trash_Source_Verification'Access,
         "cross-device trash retains edited and replaced sources");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Trash_Hidden'Access, "Empty Trash purges hidden payloads regardless of display preferences");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Old_Trash_Goes'Access, "what is too long in the trash is deleted, and nothing else");
   end Register_Tests;

   procedure Test_Trash_Deletion_Date (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Trash_Info_Codec_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Trash_Backend_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Native_Trash_Adapters (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Recycle_Bin_Trash_View (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Xdg_Trash_Move (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Trash_Name_Collisions (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Trash_Backspace_And_Encoding (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Multi_Selection_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Trash_Without_Location (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Nested_Trash_Preflight (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Macos_Home_Trash_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Stray_Home_Trash_Stays_Freedesktop (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Volume_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Finder_Volume_Trash_Needs_The_Systems_Trashes (T : in out AUnit.Test_Cases.Test_Case'Class)
     is separate;

   procedure Test_Path_Input_Opens_Trash_View (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Path_Input_Relative_To_View (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Trash_Long_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Restore_From_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Restore_From_Trash_Guards (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Restore_Checks_Trashed_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Trash_Refuses_Volume_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Restore_Url_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Empty_Trash_Operation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Empty_Trash_Partial_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Empty_Trash_Undo_Safe (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Labels_Travel_Through_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Restore_Keeps_Trash_Until_Synced (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Restore_Keeps_A_Replaced_Trash_Item (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Trash_Source_Verification (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Empty_Trash_Hidden (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Old_Trash_Goes (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Undo_Trash_Already_Restored (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Recent_Trash_Undo_Refresh (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Trash_View_Shows_Original_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Symlink_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Trash_Test_Case));
      return Result;
   end Suite;

end Files_Suite.Trash;

with Files.Model.Jobs;
with Files.Settings.Path_References.Testing;
with Files_Suite.Listings;
with Files.Preference_Types;
with Files.Model.Clipboard;
with Files.Settings.Path_References;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Context_Menu)
   procedure Test_Sequence_Cut_Paste_Into_Subdir (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Found    : Boolean;
      Src_Dir  : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "cut-seq");
      Sub      : constant String := Files_Suite.Support.Disk.Join (Src_Dir, "sub");
      Source   : constant String := Files_Suite.Support.Disk.Join (Src_Dir, "movable.txt");
      Pasted   : constant String := Files_Suite.Support.Disk.Join (Sub, "movable.txt");
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Sub);
      Files_Suite.Support.Disk.Write_File (Source, "payload");
      Files.Settings.Path_References.Testing.Set_Label (Settings, Source, Files.Preference_Types.Red);

      --  Step 1: cut a file from the source directory.
      Model := Loaded_Model (Src_Dir);
      --  Background transfers on, as in the window: the paste runs on a
      --  helper, and the window follows the move it made in the labels.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files_Suite.Support.Models.Select_Name (Model, "movable.txt");
      Open_Item_Context_Menu (Model, Settings, Result);
      Dispatch_Menu_Command
        (Model, Settings, "", Files.Commands.Cut_Selected_Items_Command, Result, Found);
      Assert (Found, "the item menu offers the cut command");
      Assert
        (Files.Model.Clipboard.Mode_Of (Model) = Files.Model.Clipboard_Cut,
         "cut records a cut clipboard intent");

      --  Step 2: navigate into the subdirectory and paste via the empty-area menu.
      Load := Files_Suite.Listings.Load_Directory (Sub, Settings);
      Files.Model.Navigate_To (Model, Sub, Load.Items);
      Open_Empty_Context_Menu (Model, Settings, Result);
      Dispatch_Menu_Command (Model, Settings, "", Files.Commands.Paste_Items_Command, Result, Found);
      Assert (Found, "the empty-area menu offers the paste command");
      Finish_Helper (Model, Settings, "the menu's Paste");
      Assert (Ada.Directories.Exists (Pasted), "paste moves the cut file into the subdirectory");
      Assert (not Ada.Directories.Exists (Source), "a cut paste removes the file from its origin");
      Assert (not Files.Model.Clipboard.Has_Items (Model), "the cut, pasted, is taken off the clipboard");
      --  The label follows the move to the path a listing gives the item,
      --  separator and all.
      declare
         Kept : Boolean := False;
      begin
         Load := Files_Suite.Listings.Load_Directory (Sub, Settings);
         for Item of Load.Items loop
            if Ada.Strings.Unbounded.To_String (Item.Name) = "movable.txt" then
               Kept := Files.Preference_Types."="
                 (Files.Settings.Path_References.Testing.Label_Of
                    (Settings, Ada.Strings.Unbounded.To_String (Item.Full_Path)),
                  Files.Preference_Types.Red);
            end if;
         end loop;
         Assert (Kept, "the moved file keeps its label under its listed path");
      end;

      --  Step 3: the move is undoable, and undo returns the file to its origin.
      Assert (Files.Model.History.Undo_Available (Model), "the cut and paste is recorded for Undo");
      Dispatch_Command (Model, Settings, Files.Commands.Undo_Command, Result);
      Finish_Helper (Model, Settings, "the Undo command");
      Assert (Ada.Directories.Exists (Source), "undo moves the cut file back to its origin");
      Assert (not Ada.Directories.Exists (Pasted), "undo removes the file from the subdirectory");
   end Test_Sequence_Cut_Paste_Into_Subdir;

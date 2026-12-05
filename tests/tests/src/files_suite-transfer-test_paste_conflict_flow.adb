with Files_Suite.Support.Models;
with Files.Model.Jobs;
with Files.Input_Actions;
with Files.Interaction;
with Guikit.Input;
with Files.Operations.Paste;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.Model.Clipboard;
with Files_Suite.Support.Disk;
separate (Files_Suite.Transfer)
   procedure Test_Paste_Conflict_Flow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Src_Dir  : constant String := Join (Root, "conflict-src");
      Dest_Dir : constant String := Join (Root, "conflict-dest");

      --  Read a file, dropping the line terminator Write_File leaves behind so the
      --  payload compares cleanly against the written text. That terminator is
      --  CRLF on Windows, not LF, and dropping only the LF left a stray CR that
      --  made every content comparison fail there.
      function Read (Path : String) return String is
         Raw  : constant String := Project_Tools.Files.Read_Raw_File (Path);
         Last : Natural := Raw'Last;
      begin
         if Last >= Raw'First and then Raw (Last) = ASCII.LF then
            Last := Last - 1;
         end if;
         if Last >= Raw'First and then Raw (Last) = ASCII.CR then
            Last := Last - 1;
         end if;
         return Raw (Raw'First .. Last);
      end Read;

      procedure Arm_Model
        (Model : out Files.Model.Window_Model;
         Names : Files.Types.String_Vectors.Vector)
      is
         Load  : Files.File_System.Directory_Load_Result;
         Paths : Files.Types.String_Vectors.Vector;
      begin
         Load := Files_Suite.Listings.Load_Directory (Dest_Dir, Settings);
         Files.Model.Initialize (Model, Dest_Dir, Load.Items, Root);
         --  In the window unless a leg says otherwise: Initialize keeps the
         --  job state a model met again had.
         Files.Model.Jobs.Set_Background_Transfers (Model, False);
         for Name of Names loop
            Paths.Append (To_Unbounded_String (Join (Src_Dir, To_String (Name))));
         end loop;
         Files.Model.Clipboard.Set (Model, Paths, Files.Model.Clipboard_Copy);
      end Arm_Model;

      One_File : Files.Types.String_Vectors.Vector;
      Two_File : Files.Types.String_Vectors.Vector;
      Model    : Files.Model.Window_Model;
      Routed   : Files.Controller.Controller_Result;
      Resolved : Files.Operation_Results.Operation_Result;
   begin
      One_File.Append (To_Unbounded_String ("a.txt"));
      Two_File.Append (To_Unbounded_String ("a.txt"));
      Two_File.Append (To_Unbounded_String ("b.txt"));

      --  Replace: the paste overwrites the destination.
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "a.txt"), "SRC");
      Write_File (Join (Dest_Dir, "a.txt"), "DEST");
      Arm_Model (Model, One_File);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
      pragma Unreferenced (Routed);
      Assert (Files.Model.Pasting.Conflict_Is_Active (Model), "a colliding paste arms the conflict dialog");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Pasting.Conflict_Name (Model),
         "a.txt",
         "the dialog names the colliding item");
      Resolved :=
        Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Replace, False);
      Files_Suite.Support.Assert_Equal
        (Resolved.Status,
         Files.Operation_Results.Operation_Success,
         "replace resolves successfully");
      Assert (not Files.Model.Pasting.Conflict_Is_Active (Model), "resolving clears the dialog");
      Files_Suite.Support.Assert_Equal
        (Read (Join (Dest_Dir, "a.txt")),
         "SRC",
         "replace overwrites the destination with the source; destination holds "
         & Read (Join (Dest_Dir, "a.txt")));

      --  Skip: the destination is left untouched and the source remains.
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "a.txt"), "SRC");
      Write_File (Join (Dest_Dir, "a.txt"), "DEST");
      Arm_Model (Model, One_File);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
      Resolved :=
        Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Skip, False);
      Files_Suite.Support.Assert_Equal
        (Resolved.Status,
         Files.Operation_Results.Operation_Success,
         "skip resolves successfully");
      Assert (not Files.Model.Pasting.Conflict_Is_Active (Model), "skip clears the dialog");
      Files_Suite.Support.Assert_Equal
        (Read (Join (Dest_Dir, "a.txt")),
         "DEST",
         "skip leaves the destination untouched");
      Assert (Ada.Directories.Exists (Join (Src_Dir, "a.txt")), "skip leaves the source in place");

      --  Rename: a uniquely named copy is created and the original is kept.
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "a.txt"), "SRC");
      Write_File (Join (Dest_Dir, "a.txt"), "DEST");
      Arm_Model (Model, One_File);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
      Resolved :=
        Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Rename, False);
      Files_Suite.Support.Assert_Equal
        (Resolved.Status,
         Files.Operation_Results.Operation_Success,
         "rename resolves successfully");
      Assert (not Files.Model.Pasting.Conflict_Is_Active (Model), "rename clears the dialog");
      Files_Suite.Support.Assert_Equal
        (Read (Join (Dest_Dir, "a.txt")),
         "DEST",
         "rename keeps the original destination");
      Files_Suite.Support.Assert_Equal
        (Read (Join (Dest_Dir, "a 2.txt")),
         "SRC",
         "rename writes the source under a unique name");

      --  Undo of the completed rename paste removes the created copy.
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Undo_Command, Model, Settings);
      Assert (not Ada.Directories.Exists (Join (Dest_Dir, "a 2.txt")), "undo removes the pasted copy");
      Assert (Ada.Directories.Exists (Join (Dest_Dir, "a.txt")), "undo keeps the pre-existing original");

      --  Apply-to-all: one decision resolves every remaining conflict.
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "a.txt"), "SRCA");
      Write_File (Join (Src_Dir, "b.txt"), "SRCB");
      Write_File (Join (Dest_Dir, "a.txt"), "DEST");
      Write_File (Join (Dest_Dir, "b.txt"), "DEST");
      Arm_Model (Model, Two_File);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
      Assert (Files.Model.Pasting.Conflict_Is_Active (Model), "two collisions arm the dialog");
      Resolved :=
        Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Replace, True);
      Files_Suite.Support.Assert_Equal
        (Resolved.Status,
         Files.Operation_Results.Operation_Success,
         "apply-to-all resolves successfully");
      Assert (not Files.Model.Pasting.Conflict_Is_Active (Model), "apply-to-all resolves both without a second prompt");
      Files_Suite.Support.Assert_Equal
        (Read (Join (Dest_Dir, "a.txt")),
         "SRCA",
         "apply-to-all replaces the first item");
      Files_Suite.Support.Assert_Equal
        (Read (Join (Dest_Dir, "b.txt")),
         "SRCB",
         "apply-to-all replaces the second item");

      --  One item at a time: Skip for a.txt alone moves the dialog on to
      --  b.txt, and Replace for it then finishes the paste. Copy, then cut:
      --  a cut must leave the skipped item's source where it was.
      for Cut in Boolean loop
         Reset_Root;
         Ada.Directories.Create_Path (Src_Dir);
         Ada.Directories.Create_Path (Dest_Dir);
         Write_File (Join (Src_Dir, "a.txt"), "SRCA");
         Write_File (Join (Src_Dir, "b.txt"), "SRCB");
         Write_File (Join (Dest_Dir, "a.txt"), "DESTA");
         Write_File (Join (Dest_Dir, "b.txt"), "DESTB");
         Arm_Model (Model, Two_File);
         --  In a helper, as the window runs a paste.
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         if Cut then
            Files.Model.Clipboard.Set (Model, Files.Model.Clipboard.Paths (Model), Files.Model.Clipboard_Cut);
         end if;
         Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Pasting.Conflict_Name (Model), "a.txt", "the dialog asks about a.txt first");
         Files_Suite.Support.Discard (
           Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Skip, False));
         Assert (Files.Model.Pasting.Conflict_Is_Active (Model), "a choice for one item leaves the other to ask about");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Pasting.Conflict_Name (Model), "b.txt", "the dialog moves on to b.txt");
         Resolved := Complete_Operation
           (Model, Settings,
            Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Replace,
                                                           False));
         Files_Suite.Support.Assert_Equal
           (Resolved.Status, Files.Operation_Results.Operation_Success, "the second choice finishes the paste");
         Assert (not Files.Model.Pasting.Conflict_Is_Active (Model), "and closes the dialog");
         Files_Suite.Support.Assert_Equal (Read (Join (Dest_Dir, "a.txt")), "DESTA", "the skipped item is untouched");
         Files_Suite.Support.Assert_Equal (Read (Join (Dest_Dir, "b.txt")), "SRCB", "the replaced item is overwritten");
         Assert (Ada.Directories.Exists (Join (Src_Dir, "a.txt")), "the skipped item's source stays");
         Assert (Ada.Directories.Exists (Join (Src_Dir, "b.txt")) /= Cut,
                 (if Cut then "a cut moves the replaced item's source" else "a copy keeps the replaced item's source"));
         Assert (Files.Model.Clipboard.Has_Items (Model) /= Cut,
                 (if Cut then "a cut that moved an item empties the clipboard"
                  else "a copy keeps the clipboard for another paste"));
      end loop;

      --  A cut whose every item is skipped moved nothing: the clipboard
      --  keeps it, to paste somewhere else.
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "a.txt"), "SRC");
      Write_File (Join (Dest_Dir, "a.txt"), "DEST");
      Arm_Model (Model, One_File);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files.Model.Clipboard.Set (Model, Files.Model.Clipboard.Paths (Model), Files.Model.Clipboard_Cut);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
      --  Every item skipped: nothing is left for a helper to run.
      Resolved := Complete_Operation
        (Model, Settings,
         Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Skip, False),
         Expect_Helper => False);
      Files_Suite.Support.Assert_Equal
        (Resolved.Status, Files.Operation_Results.Operation_Success, "skipping the cut's only item resolves");
      Assert (Ada.Directories.Exists (Join (Src_Dir, "a.txt")), "the skipped cut's source stays");
      Assert (Files.Model.Clipboard.Has_Items (Model)
              and then Files.Model."=" (Files.Model.Clipboard.Mode_Of (Model), Files.Model.Clipboard_Cut),
              "a cut that moved nothing keeps the clipboard, still a cut");

      --  Cancel: the whole paste aborts with no filesystem change.
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "a.txt"), "SRC");
      Write_File (Join (Dest_Dir, "a.txt"), "DEST");
      Arm_Model (Model, One_File);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
      Resolved :=
        Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Cancel, False);
      Files_Suite.Support.Assert_Equal
        (Resolved.Status,
         Files.Operation_Results.Operation_Success,
         "cancel resolves successfully");
      Assert (not Files.Model.Pasting.Conflict_Is_Active (Model), "cancel clears the dialog");
      Files_Suite.Support.Assert_Equal
        (Read (Join (Dest_Dir, "a.txt")),
         "DEST",
         "cancel changes nothing at the destination");
      Assert (not Ada.Directories.Exists (Join (Dest_Dir, "a 2.txt")), "cancel writes no copy");
      Assert (Files.Model.Clipboard.Has_Items (Model), "cancel keeps the clipboard for a retry");

      --  The dialog's buttons, clicked: each reaches the choice it names
      --  through Interaction and the controller, as the window sends it.
      declare
         use Files.Input_Actions;
         type Button_Case is record
            Button : Conflict_Button_Kind;
            Target : String (1 .. 4);
            Copy   : Boolean;
         end record;
         Cases : constant array (1 .. 3) of Button_Case :=
           [(Conflict_Button_Replace, "SRC ", False),
            (Conflict_Button_Skip, "DEST", False),
            (Conflict_Button_Rename, "DEST", True)];
         Settings_Copy : Files.Settings.Settings_Model := Settings;
         Clicked       : Files.Interaction.Interaction_Result;
      begin
         for Case_Of of Cases loop
            Reset_Root;
            Ada.Directories.Create_Path (Src_Dir);
            Ada.Directories.Create_Path (Dest_Dir);
            Write_File (Join (Src_Dir, "a.txt"), "SRC");
            Write_File (Join (Dest_Dir, "a.txt"), "DEST");
            Arm_Model (Model, One_File);
            --  In a helper, as the window runs the paste a click resolves.
            Files.Model.Jobs.Set_Background_Transfers (Model, True);
            Routed :=
              Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
            Assert (Files.Model.Pasting.Conflict_Is_Active (Model), "a colliding paste arms the dialog for a click");
            Files.Interaction.Apply_Input_Action
              (Model, Settings_Copy, "",
               (Kind => Conflict_Click_Input_Action, Conflict_Button => Case_Of.Button),
               Guikit.Input.No_Modifiers, Clicked);
            Files_Suite.Support.Discard (Files_Suite.Support.Models.Finish_Paste (Model, Settings));
            Assert
              (not Files.Model.Pasting.Conflict_Is_Active (Model),
               Conflict_Button_Kind'Image (Case_Of.Button) & " clicked closes the dialog");
            Files_Suite.Support.Assert_Equal
              (Read (Join (Dest_Dir, "a.txt")),
               Ada.Strings.Fixed.Trim (Case_Of.Target, Ada.Strings.Right),
               Conflict_Button_Kind'Image (Case_Of.Button) & " clicked leaves the destination as it says");
            Assert
              (Ada.Directories.Exists (Join (Dest_Dir, "a 2.txt")) = Case_Of.Copy,
               Conflict_Button_Kind'Image (Case_Of.Button)
               & (if Case_Of.Copy then " clicked writes the renamed copy" else " clicked writes no renamed copy"));
            if Case_Of.Copy then
               Files_Suite.Support.Assert_Equal
                 (Read (Join (Dest_Dir, "a 2.txt")), "SRC", "the renamed copy holds the source");
            end if;
         end loop;
      end;

      --  A dangling link holding the name is a conflict too: the listing the
      --  dialog is armed from must not drop it, and Replace puts the file there.
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "a.txt"), "SRC");
      if Hostkit.Fs.Create_Link ("missing-target", Join (Dest_Dir, "a.txt")) then
         Arm_Model (Model, One_File);
         Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Paste_Items_Command, Model, Settings);
         Assert
           (Files.Model.Pasting.Conflict_Is_Active (Model), "a dangling link at the name arms the conflict dialog");
         Resolved :=
           Files.Operations.Paste.Resolve_Paste_Conflict (Model, Settings, Files.Operations.Paste.Choice_Replace,
                                                          False);
         Files_Suite.Support.Assert_Equal
           (Resolved.Status,
            Files.Operation_Results.Operation_Success,
            "replacing a dangling link resolves successfully");
         Assert (not Hostkit.Fs.Is_Link (Join (Dest_Dir, "a.txt")), "replace removes the dangling link");
         Files_Suite.Support.Assert_Equal
           (Read (Join (Dest_Dir, "a.txt")),
            "SRC",
            "replace puts the source where the dangling link was");
      else
         Files_Suite.Support.Disk.Link_Not_Made ("Test_Paste_Conflict_Flow", Files_Suite.Support.Disk.Symbolic_Link);
      end if;
   end Test_Paste_Conflict_Flow;

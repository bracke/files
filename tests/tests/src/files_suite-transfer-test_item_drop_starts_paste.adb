with Files_Suite.Listings;
with Guikit.Input;
with Files.Operation_Results;
with Files.Model.Clipboard;
with Files.Model.Jobs;
separate (Files_Suite.Transfer)
   --  Items dropped on a folder: moved without Ctrl, copied with it, in the
   --  window and in a helper (as the window runs it). A drop is no paste
   --  from the clipboard: what the clipboard holds stays.
   procedure Test_Item_Drop_Starts_Paste (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Controller.Controller_Status;
      use type Files.Model.Clipboard_Mode;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Folder   : constant String := Join (Root, "item-drop");
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Outcome  : Files.Controller.Controller_Result;
      Ctrl     : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Held     : Files.Types.String_Vectors.Vector;
   begin
      Ctrl (Guikit.Input.Control_Key) := True;
      for Background in Boolean loop
         for Copy in Boolean loop
            declare
               Where : constant String :=
                 (if Background then " (in a helper)" else " (in the window)")
                 & (if Copy then " with Ctrl" else "");
            begin
               Reset_Root;
               Ada.Directories.Create_Path (Join (Folder, "target"));
               Write_File (Join (Folder, "moved.txt"), "moved");
               Write_File (Join (Folder, "other.txt"), "other");
               Load := Files_Suite.Listings.Load_Directory (Folder, Settings);
               Files.Model.Initialize (Model, Folder, Load.Items, Root);
               Files.Model.Jobs.Set_Background_Transfers (Model, Background);
               Held.Clear;
               Held.Append (To_Unbounded_String (Join (Folder, "other.txt")));
               Files.Model.Clipboard.Set (Model, Held, Files.Model.Clipboard_Copy);
               Files.Model.Selection.Select_Visible
                 (Model, Files.Model.Visible_Index_Of (Model, Join (Folder, "moved.txt")));

               Outcome :=
                 Files.Controller.Handle_Item_Drop
                   (Model, Settings, Files.Model.Visible_Index_Of (Model, Join (Folder, "other.txt")),
                    (if Copy then Ctrl else Guikit.Input.No_Modifiers));
               Assert (Outcome.Status = Files.Controller.Controller_Ignored, "a drop on a file is ignored" & Where);
               Assert (Ada.Directories.Exists (Join (Folder, "moved.txt")), "a drop on a file moves nothing" & Where);

               Outcome :=
                 Files.Controller.Handle_Item_Drop
                   (Model, Settings, Files.Model.Visible_Index_Of (Model, Join (Folder, "target")),
                    (if Copy then Ctrl else Guikit.Input.No_Modifiers));
               Assert (Outcome.Status = Files.Controller.Controller_Command_Executed,
                       "a drop on a folder starts a paste" & Where);
               Assert (Outcome.Command
                         = (if Copy then Files.Commands.Copy_To_Command else Files.Commands.Move_To_Command),
                       (if Copy then "a drop with Ctrl reports a copy" else "a drop without Ctrl reports a move")
                       & Where);
               Files_Suite.Support.Assert_Equal
                 (Complete_Operation (Model, Settings, Outcome.Operation, Expect_Helper => Background).Status,
                  Files.Operation_Results.Operation_Success, "the dropped paste succeeds" & Where);
               Assert
                 (Ada.Directories.Exists (Join (Join (Folder, "target"), "moved.txt")),
                  "the dropped selection lands in the folder dropped on" & Where);
               Assert (Ada.Directories.Exists (Join (Folder, "moved.txt")) = Copy,
                       (if Copy then "a drop with Ctrl copies, keeping the source"
                        else "a drop without Ctrl moves the selection") & Where);
               Assert (Files.Model.Clipboard.Has_Items (Model)
                       and then Files.Model.Clipboard.Mode_Of (Model) = Files.Model.Clipboard_Copy,
                       "a drop leaves the clipboard as it was" & Where);
            end;
         end loop;
      end loop;
   end Test_Item_Drop_Starts_Paste;

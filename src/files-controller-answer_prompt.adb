with Files.Folder_Differences;
with Files.Media_Facts;
with Files.Operations.Paste;
with Ada.Calendar;
with Files.Operations.Archives;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Files.Controller.Operation_Commands;
with Files.Items;
with Files.Jobs.Helper_Modes;
with Files.Model.Network;
with Files.Model.Rename;
with Files.Operations.Editing;
with Files.Prompts;
separate (Files.Controller)
   function Answer_Prompt
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is
      use type Files.Model.Prompt_Kind;
      use type Files.Prompts.Rename_Problem;
      Query : constant String := Files.Model.Command_Palette.Query (Model);
   begin
      case Files.Model.Command_Palette.Prompt_Of (Model) is
         when Files.Model.Prompt_Select_Matching =>
            if Query = "" or else Files.Model.Selection.Matching_Count (Model, Query) = 0 then
               return Make_Result (Controller_Ignored);
            end if;
            Files.Model.Command_Palette.Close (Model);
            Files.Model.Selection.Select_Matching (Model, Query);
            return Make_Result (Controller_Command_Executed, Files.Commands.Select_Matching_Command);
         when Files.Model.Prompt_Rename_Many =>
            declare
               Problem : Files.Prompts.Rename_Problem;
               Names   : constant Files.Types.String_Vectors.Vector :=
                 Files.Prompts.Renamed
                   (Files.Model.Rename.Selected_Names (Model), Query, Files.Model.Rename.Folder_Names (Model), Problem);
            begin
               if Problem /= Files.Prompts.No_Problem then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               --  The usual rename of the selection, each field given its
               --  new name, committed at once: one undo, the same errors.
               if not Files.Model.Rename.Is_Active (Model) then
                  Files.Model.Rename.Toggle (Model);
               end if;
               Files.Model.Rename.Set_Texts (Model, Names);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Rename_Many_Command,
                  Files.Operations.Editing.Commit_Rename (Model, Settings));
            end;
         when Files.Model.Prompt_Connect_Server =>
            declare
               --  Row 1 is what was typed; row 1 + N the Nth server known.
               Known   : constant Files.Types.String_Vectors.Vector := Files.Model.Network.Known_Servers (Model);
               Id      : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
               Address : constant String :=
                 (if Id >= 2 and then Id - 1 <= Natural (Known.Length)
                  then Ada.Strings.Unbounded.To_String (Known (Id - 1))
                  else Files.Prompts.Server_Address (Query));
            begin
               if Address = "" then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               Files.Model.Network.Request_Connection (Model, Address);
               return Make_Result (Controller_Command_Executed, Files.Commands.Connect_To_Server_Command);
            end;
         when Files.Model.Prompt_Save_Search | Files.Model.Prompt_Rename_Search =>
            --  Carried out as the settings command it is, which reads the
            --  name from the prompt still open and closes it.
            if not Search_Name_Is_Chosen (Model) then
               return Make_Result (Controller_Ignored);
            end if;
            return Make_Result
              (Controller_Needs_Settings_Path,
               (if Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Save_Search
                then Files.Commands.Save_Search_Command else Files.Commands.Rename_Saved_Search_Command));
         when Files.Model.Prompt_Run_Command =>
            return Make_Result (Controller_Needs_Settings_Path, Files.Commands.Run_Own_Command);
         when Files.Model.Prompt_Forget_Command =>
            return Make_Result (Controller_Needs_Settings_Path, Files.Commands.Forget_Own_Command);
         when Files.Model.Prompt_Note =>
            --  As a saved search's name: the settings command reads it.
            return Make_Result (Controller_Needs_Settings_Path, Files.Commands.Edit_Note_Command);
         when Files.Model.Prompt_Password =>
            if Query = "" or else Query'Length > Files.Jobs.Helper_Modes.Max_Secret then
               return Make_Result (Controller_Ignored);
            end if;
            declare
               Archives : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Protected_Archives (Model);
               Entry_Name : constant String := Files.Model.Command_Palette.Protected_Entry (Model);
            begin
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Extract_Archive_Command,
                  Operation_Commands.Extract_Archives (Model, Settings, Archives, Query, Entry_Name));
            end;
         when Files.Model.Prompt_Extract_Entry =>
            declare
               Archive : constant Files.Items.Item_Vectors.Vector := Files.Model.Command_Palette.Entry_Archive (Model);
               Id      : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
               Names   : constant Files.Types.String_Vectors.Vector :=
                 (if Id = 0 then Files.Types.String_Vectors.Empty_Vector
                  else Files.Model.Command_Palette.Matching_Entries (Model, Limit => Id));
            begin
               if Id = 0 or else Natural (Names.Length) < Id then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Extract_Entry_Command,
                  Operation_Commands.Extract_Archives
                    (Model, Settings, Archive, Entry_Name => Ada.Strings.Unbounded.To_String (Names (Id))));
            end;
         when Files.Model.Prompt_Template =>
            declare
               Templates : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Matching_Templates (Model);
               Id        : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
            begin
               if Id not in 1 .. Templates.Last_Index then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.New_From_Template_Command,
                  Operation_Commands.New_From_Template
                    (Model, Settings, Files.Items.Item_Vectors.To_Vector (Templates (Id), 1)));
            end;
         when Files.Model.New_Password_Prompt =>
            declare
               Encrypting : constant Boolean :=
                 Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Encrypt;
               Command    : constant Files.Commands.Command_Id :=
                 (if Encrypting then Files.Commands.Encrypt_Selected_Command
                  else Files.Commands.Compress_Protected_Command);
            begin
               if Query = "" or else Query'Length > Files.Jobs.Helper_Modes.Max_Secret then
                  return Make_Result (Controller_Ignored);
               elsif Files.Model.Command_Palette.First_Password (Model) = "" then
                  Files.Model.Command_Palette.Keep_First_Password (Model, Query);
                  return Make_Result (Controller_Command_Executed, Command);
               elsif Files.Model.Command_Palette.First_Password (Model) /= Query then
                  Files.Model.Command_Palette.Ask_New_Password_Again (Model);
                  return Make_Result (Controller_Command_Executed, Command);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Command,
                  Operation_Commands.Compress_Selected
                    (Model, Settings,
                     (if Encrypting then Files.Operations.Archives.Seven_Zip_Archive
                      else Files.Operations.Archives.Zip_Archive),
                     Password => Query));
            end;
         when Files.Model.Prompt_Add_To_Archive =>
            declare
               Archives : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Matching_Archives (Model);
               Id       : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
            begin
               if Id not in 1 .. Archives.Last_Index then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Add_To_Archive_Command,
                  Operation_Commands.Add_To_Archive
                    (Model, Settings, Ada.Strings.Unbounded.To_String (Archives (Id).Full_Path)));
            end;
         when Files.Model.Prompt_Verify_Checksum =>
            declare
               Expected : constant String := Files.Prompts.Checksum_Digits (Query);
            begin
               if Expected = "" then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               Files.Model.Info_Pane.Request_Checksum (Model, Expected);
               return Make_Result (Controller_Command_Executed, Files.Commands.Verify_Checksum_Command);
            end;
         when Files.Model.Prompt_Change_Date =>
            declare
               Unused : Ada.Calendar.Time;
            begin
               if not Files.Prompts.Typed_Time (Query, Unused) then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Change_Date_Command,
                  Operation_Commands.Set_Modified_Time (Model, Settings, Query));
            end;
         when Files.Model.Prompt_Resize_Pictures =>
            declare
               use type Files.Prompts.Picture_Size_Kind;
               --  Nothing typed: one of the sizes offered.
               Size : constant String :=
                 (if Query /= "" then Query
                  elsif Files.Model.Command_Palette.Selected_Id (Model) = 2 then "25%"
                  else "50%");
            begin
               if Files.Prompts.Typed_Picture_Size (Size).Kind = Files.Prompts.No_Size then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Resize_Pictures_Command,
                  Operation_Commands.Copy_Pictures
                    (Model, Settings, Files.Operations.Editing.Same_Format, Size));
            end;
         when Files.Model.Prompt_Crop_Pictures =>
            declare
               use type Files.Prompts.Crop_Kind;
               --  Nothing typed: one of the shapes offered.
               Crop : constant String :=
                 (if Query /= "" then Query
                  else Files.Overlays.Command_Palette.Offered_Shape (Files.Model.Command_Palette.Selected_Id (Model)));
            begin
               if Files.Prompts.Typed_Crop (Crop).Kind = Files.Prompts.No_Crop then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Crop_Pictures_Command,
                  Operation_Commands.Copy_Pictures
                    (Model, Settings, Files.Operations.Editing.Same_Format, Crop => Crop));
            end;
         when Files.Model.Prompt_Take_Pages =>
            declare
               use type Files.Prompts.Page_Choice_Kind;
               Typed : constant Files.Prompts.Page_Choice := Files.Prompts.Typed_Pages (Query);
               Parts : constant Boolean :=
                 Typed.Kind = Files.Prompts.One_Document
                 and then Files.Model.Command_Palette.Selected_Id (Model) = 2;
               Pages : constant String :=
                 (if Query = "" then Files.Prompts.Each_Page_Mark
                  elsif Parts then Files.Prompts.Each_Part_Mark & Query
                  else Query);
            begin
               if Files.Prompts.Typed_Pages (Pages).Kind = Files.Prompts.No_Pages then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Take_Pages_Command,
                  Operation_Commands.Take_Pages (Model, Settings, Pages));
            end;
         when Files.Model.Prompt_Tree_Permissions =>
            declare
               Mode   : constant String :=
                 (if Query /= "" then Ada.Strings.Fixed.Trim (Query, Ada.Strings.Both)
                  else Files.Overlays.Command_Palette.Offered_Mode (Files.Model.Command_Palette.Selected_Id (Model)));
               Unused : Natural;
            begin
               if not Files.Prompts.Typed_Mode (Mode, Unused) then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Set_Tree_Permissions_Command,
                  Operation_Commands.Set_Tree_Permissions (Model, Settings, Mode));
            end;
         when Files.Model.Prompt_Erase =>
            Files.Model.Command_Palette.Close (Model);
            return Make_Result
              (Controller_Command_Executed, Files.Commands.Erase_Selected_Command,
               Operation_Commands.Erase_Selected (Model, Settings));
         when Files.Model.Prompt_Sound_Field =>
            declare
               Id : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
            begin
               if Files.Model.Command_Palette.Names_Wanted_Of (Model) /= ""
                 or else Files.Model.Command_Palette.Names_Are_Unreadable (Model)
                 or else Id - 1 not in 0 .. Files.Media_Facts.Sound_Field'Pos (Files.Media_Facts.Sound_Field'Last)
               then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Ask_Sound_Value (Model, Files.Media_Facts.Sound_Field'Val (Id - 1));
               return Make_Result (Controller_Command_Executed, Files.Commands.Edit_Sound_Details_Command);
            end;
         when Files.Model.Prompt_Sound_Value =>
            declare
               Field : constant Files.Media_Facts.Sound_Field := Files.Model.Command_Palette.Asked_Field (Model);
               Song  : constant Files.Items.Item_Vectors.Vector := Files.Model.Command_Palette.Song_Of (Model);
            begin
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Edit_Sound_Details_Command,
                  Operation_Commands.Set_Sound_Detail (Model, Settings, Song, Field, Query));
            end;
         when Files.Model.Prompt_Sync_Folders =>
            declare
               use Files.Folder_Differences;
               Left  : constant String := Files.Model.Command_Palette.Left_Folder (Model);
               Right : constant String := Files.Model.Command_Palette.Right_Folder (Model);
               Found : constant Comparison := Files.Model.Command_Palette.Comparison_Of (Model);
               Id    : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
               Way   : constant Direction :=
                 (case Id is when 2 => To_Right, when 3 => To_Left, when others => Both_Ways);
            begin
               if not Found.Read or else Found.Entries.Is_Empty or else Id not in 1 .. 4
                 or else (Id > 1 and then Copied_Count (Found, Way) = 0)
               then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               if Id = 1 then
                  return Show_Differences (Model, Left, Right, Found);
               end if;
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Compare_Folders_Command,
                  Files.Operations.Paste.Bring_Up_To_Date (Model, Settings, Left, Right, Found, Way));
            end;
         when Files.Model.No_Prompt =>
            return Make_Result (Controller_Ignored);
      end case;
   end Answer_Prompt;

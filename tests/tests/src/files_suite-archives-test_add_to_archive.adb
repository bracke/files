with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Model.Command_Palette;
with Files.Operations.Archives.Tars;
with Files.Overlays.Command_Palette;
with Guikit.Input;
with Hostkit.Metadata;
separate (Files_Suite.Archives)
   --  Items are added to an archive chosen in the prompt: what it holds stays,
   --  a name it has is numbered, and Undo brings the old archive back.
   procedure Test_Add_To_Archive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Zlib.Status_Code;
      package Palette renames Files.Model.Command_Palette;

      Settings  : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir       : constant String := Join (Root, "adding");
      Long_Name : constant String := [1 .. 120 => 'n'] & ".txt";
      type Text_Access is access String;
      --  Not on the stack, which is 1 MiB on Windows and in CI.
      Large     : constant Text_Access := new String (1 .. 700_000);
      Model     : Files.Model.Window_Model;
      Step      : Files.Operation_Results.Operation_Result;
      Status    : Zlib.Status_Code;

      --  Add the item called Name to Archive through the prompt.
      procedure Add (Name, Archive : String) is
      begin
         Select_Name (Model, Name);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Add_To_Archive_Command, Model), "it can be added");
         Files_Suite.Support.Models.Run_Command (Files.Commands.Add_To_Archive_Command, Model);
         Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Add_To_Archive, "which archive is asked for");
         Palette.Set_Query (Model, Archive);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Step := Complete_Operation
           (Model, Settings,
            Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation);
         if Step.Status = Files.Operation_Results.Operation_Success then
            Files_Suite.Support.Assert_Equal
              (Files.Model.Last_Error_Key (Model), "", "adding to " & Archive & " leaves nothing to say");
         end if;
         Await_View (Model, Settings);
      end Add;

      --  What Archive holds, extracted into a new folder.
      function Held_In (Archive : String; Password : String := "") return String is
         Folder : constant String := Join (Root, "held");
      begin
         if Ada.Directories.Exists (Folder) then
            Ada.Directories.Delete_Tree (Folder);
         end if;
         Ada.Directories.Create_Directory (Folder);
         if Files.Operations.Archives.Tars.Is_Compressed_Or_Tar (Archive) then
            declare
               Left_Out : Natural;
            begin
               Files.Operations.Archives.Tars.Extract (Join (Dir, Archive), Folder, Left_Out, Status);
            end;
         else
            Zlib.Extract_Archive_File_To_Directory (Join (Dir, Archive), Folder, Password, Status);
         end if;
         Assert (Status = Zlib.Ok, Archive & " is whole: " & Status'Image);
         return Folder;
      end Held_In;

      function Bytes_Of (Archive : String) return String is
        (Project_Tools.Files.Read_Raw_File (Join (Dir, Archive)));
   begin
      Reset_Root;
      for I in Large'Range loop
         Large (I) := Character'Val ((I mod 7919) * (I mod 7919) mod 251);
      end loop;
      Ada.Directories.Create_Path (Join (Dir, "set/inner"));
      Write_Binary_File (Join (Dir, "set/top.txt"), "top");
      Write_Binary_File (Join (Dir, "set/inner/" & Long_Name), Large.all);
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      for Format in Files.Operations.Archives.New_Archive_Format loop
         Select_Name (Model, "set");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Compress_Selected (Model, Settings, Format));
         Await_View (Model, Settings);
      end loop;
      declare
         Paths : constant Files.Types.String_Vectors.Vector := [To_Unbounded_String (Join (Dir, "set/top.txt"))];
         Names : constant Files.Types.String_Vectors.Vector := [To_Unbounded_String ("set/top.txt")];
      begin
         Files.Operations.Archives.Tars.Write
           (Files.Operations.Archives.Plain_Tar_Archive, Paths, Names, Join (Dir, "plain.tar"), Status);
         Assert (Status = Zlib.Ok, "a plain tar is written: " & Status'Image);
      end;

      --  What is added: a new name, and one the archives hold already.
      Ada.Directories.Delete_Tree (Join (Dir, "set"));
      Write_Binary_File (Join (Dir, "extra.txt"), "extra");
      Write_Binary_File (Join (Dir, "set"), "a file by that name");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);

      for Name of Files.Types.String_Vectors.Vector'
        [To_Unbounded_String ("set.zip"), To_Unbounded_String ("set.7z"), To_Unbounded_String ("set.tar.zst"),
         To_Unbounded_String ("set.tar.gz"), To_Unbounded_String ("set.tar.xz"), To_Unbounded_String ("plain.tar")]
      loop
         declare
            Archive : constant String := To_String (Name);
            Before  : constant String := Bytes_Of (Archive);
         begin
            Add ("extra.txt", Archive);
            Files_Suite.Support.Assert_Equal
              (Step.Status, Files.Operation_Results.Operation_Success, "a file is added to " & Archive);
            Files_Suite.Support.Assert_Equal
              (To_String (Files.Model.Selection.Selected_Item (Model).Name), Archive, "which is selected");
            Add ("set", Archive);
            Files_Suite.Support.Assert_Equal
              (Step.Status, Files.Operation_Results.Operation_Success, "and another to " & Archive);
            declare
               Held : constant String := Held_In (Archive);
            begin
               Assert (File_Has_Bytes (Join (Held, "set/top.txt"), "top"), Archive & " keeps its files");
               Assert (Archive = "plain.tar" or else File_Has_Bytes (Join (Held, "set/inner/" & Long_Name), Large.all),
                       Archive & " keeps a long name and its bytes");
               Assert (File_Has_Bytes (Join (Held, "extra.txt"), "extra"), Archive & " holds the new file");
               Assert (File_Has_Bytes (Join (Held, "set 2"), "a file by that name"),
                       "a name " & Archive & " has is numbered");
            end;
            for Time in 1 .. 2 loop
               Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
               Files_Suite.Support.Assert_Equal
                 (To_String (Step.Error_Key), "", "adding to " & Archive & " is undone, time" & Time'Image);
               Files_Suite.Support.Assert_Equal
                 (Files.Model.Last_Error_Key (Model), "", "nothing is said of it, time" & Time'Image);
               Await_View (Model, Settings);
            end loop;
            Assert (Bytes_Of (Archive) = Before, "undone twice, " & Archive & " is what it was");
         end;
      end loop;

      --  A protected ZIP keeps its files protected; what is added is not.
      Zlib.ZIP_File
        (Join (Dir, "extra.txt"), Join (Dir, "locked.zip"), "secret.txt", Zlib.ZIP_Deflate, Status, Password => "key");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Add ("extra.txt", "locked.zip");
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "a file is added to a protected ZIP");
      Assert (File_Has_Bytes (Join (Held_In ("locked.zip", "key"), "secret.txt"), "extra"), "its own file still opens");

      --  One that is no archive, and a damaged one, stay as they are.
      for Text of Files.Types.String_Vectors.Vector'
        [To_Unbounded_String ("no archive"),
         To_Unbounded_String (Bytes_Of ("set.zip") (1 .. 400))]
      loop
         Write_Binary_File (Join (Dir, "broken.zip"), To_String (Text));
         Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
         Add ("extra.txt", "broken.zip");
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Failed, "a broken archive is not added to");
         Files_Suite.Support.Assert_Equal
           (To_String (Step.Error_Key), "error.add_archive.unreadable", "and that is why");
         Assert (Bytes_Of ("broken.zip") = To_String (Text), "it stays as it was");
      end loop;

      --  The archive keeps who may read it.
      if Hostkit.Host.Current /= Hostkit.Host.Windows then
         declare
            Known : Boolean;
         begin
            Assert (Hostkit.Metadata.Set_Permissions (Join (Dir, "set.zip"), 8#600#), "made private");
            Add ("extra.txt", "set.zip");
            Assert (Hostkit.Metadata.File_Permission_Bits (Join (Dir, "set.zip"), Known) = 8#600#,
                    "a private archive stays private");
         end;
      end if;
   end Test_Add_To_Archive;

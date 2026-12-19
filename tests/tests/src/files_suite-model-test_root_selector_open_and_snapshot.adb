with Ada.Directories;
with Ada.Text_IO;
with Files.Operations.Tree;
with Files.Settings.Path_References;
with Files_Suite.Support.Disk;
with Files.File_System_Types;
with Files.Rendering.Testing;
with Files.Model.Root_Selector;
with Files.Model.Settings_Pane;
separate (Files_Suite.Model)
   procedure Test_Root_Selector_Open_And_Snapshot (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model := Sample_Model;
      Entries  : Files.File_System_Types.Root_Entry_Vectors.Vector;
      Result   : Files.Controller.Controller_Result;
      Snapshot : Files.Rendering.View_Snapshot;

      function Mount_With_Detail (Name : String) return String is
        (Files.Localization.Text
           ("root.detail",
            Files.Localization.Argument_List'
              [(To_Unbounded_String ("label"),
                To_Unbounded_String (Files.Localization.Text ("root.mount", "name", Name))),
               (To_Unbounded_String ("detail"), To_Unbounded_String ("ext4"))]));
   begin
      Files.Model.Set_Error (Model, "error.path.missing");
      Result := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Select_Drive_Command, Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Result.Command,
         Files.Commands.Select_Drive_Command,
         "drive selector command is routed");
      Assert (Files.Model.Root_Selector.Is_Open (Model), "drive selector opens root selector");
      Assert (not Files.Model.Settings_Pane.Is_Open (Model), "root selector opening closes settings pane");
      Assert (Files.Model.Root_Selector.Count (Model) >= 1, "root selector contains at least one root");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Root_Selector.Selected_Index (Model),
         1,
         "root selector selects the first root by default");
      Assert (Files.Model.Root_Selector.Path (Model, 1) /= "", "root selector exposes a root path");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Root_Selector.Path (Model, 99),
         "",
         "invalid root selector index returns empty path");

      Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
      Assert (Snapshot.Root_Selector_Open, "snapshot captures root selector visibility");
      Assert (not Snapshot.Settings_Pane_Open, "snapshot exposes root selector as exclusive settings modal");
      Files_Suite.Support.Assert_Equal
        (Snapshot.Root_Selected_Index,
         1,
         "snapshot captures selected root selector row");
      Files_Suite.Support.Assert_Equal
        (Natural (Snapshot.Roots.Length),
         Files.Model.Root_Selector.Count (Model),
         "snapshot captures one root selector row per root");
      for Index in 1 .. Files.Model.Root_Selector.Count (Model) loop
         Files_Suite.Support.Assert_Equal
           (To_String (Snapshot.Roots (Index).Path),
            Files.Model.Root_Selector.Path (Model, Index),
            "each root selector row carries its root's path");
      end loop;
      Assert (To_String (Snapshot.Roots (1).Label) /= "", "root selector label is non-empty");
      Entries.Clear;
      Entries.Append
        (Files.File_System_Types.Root_Entry'
           (Path  => To_Unbounded_String ("/tmp/example-mount"),
            Label => To_Unbounded_String ("root.mount"),
            Name  => To_Unbounded_String ("example-mount"),
            Detail => Null_Unbounded_String,
            Kind  => Files.File_System_Types.Root_Mount,
            Volume_Name => To_Unbounded_String ("example-mount"),
            Removable => True,
            others => <>));
      Files.Model.Root_Selector.Open (Model, Entries);
      Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
      Assert
        (To_String (Snapshot.Roots (1).Label) =
         Files.Localization.Text ("root.mount", "name", "example-mount"),
         "root selector renders the root kind's localized pattern");
      Entries.Clear;
      Entries.Append
        (Files.File_System_Types.Root_Entry'
           (Path  => To_Unbounded_String ("/tmp/example-mount"),
            Label => To_Unbounded_String ("root.mount"),
            Name  => To_Unbounded_String ("example-mount"),
            Detail => To_Unbounded_String ("ext4"),
            Kind  => Files.File_System_Types.Root_Mount,
            Volume_Name => To_Unbounded_String ("example-mount"),
            Removable => True,
            others => <>));
      Files.Model.Root_Selector.Open (Model, Entries);
      Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
      Assert
        (To_String (Snapshot.Roots (1).Label) = Mount_With_Detail ("example-mount"),
         "root selector renders localized platform detail suffix");

      --  A name may hold any character a file name can, '|' too: it was a
      --  token separator, and "a|b" with a detail showed as "a" with "b|ext4".
      Entries.Clear;
      Entries.Append
        (Files.File_System_Types.Root_Entry'
           (Path  => To_Unbounded_String ("/tmp/a|b"),
            Label => To_Unbounded_String ("root.mount"),
            Name  => To_Unbounded_String ("a|b"),
            Detail => To_Unbounded_String ("ext4"),
            Kind  => Files.File_System_Types.Root_Mount,
            Volume_Name => To_Unbounded_String ("a|b"),
            Removable => True,
            others => <>));
      Files.Model.Root_Selector.Open (Model, Entries);
      Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
      Files_Suite.Support.Assert_Equal
        (To_String (Snapshot.Roots (1).Label), Mount_With_Detail ("a|b"),
         "a mount whose name holds '|' keeps its whole name and its detail");

      --  A favorite that names a file is shown with that file's icon, a
      --  favorite folder with a folder's.
      Entries.Clear;
      Entries.Append
        (Files.File_System_Types.Root_Entry'
           (Path  => To_Unbounded_String ("/tmp/notes.txt"),
            Label => To_Unbounded_String ("root.favorite"),
            Name  => To_Unbounded_String ("notes.txt"),
            Kind  => Files.File_System_Types.Root_Favorite,
            Is_File => True,
            others => <>));
      Entries.Append
        (Files.File_System_Types.Root_Entry'
           (Path  => To_Unbounded_String ("/tmp/work"),
            Label => To_Unbounded_String ("root.favorite"),
            Name  => To_Unbounded_String ("work"),
            Kind  => Files.File_System_Types.Root_Favorite,
            others => <>));
      Files.Model.Root_Selector.Open (Model, Entries);
      Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
      declare
         use type Files.File_Types.Icon_Kind;
      begin
         Assert (Snapshot.Roots (1).Icon /= Files.File_Types.Folder_Icon,
                 "a favorite file is not shown as a folder: " & Snapshot.Roots (1).Icon'Image);
         Assert (Snapshot.Roots (1).Icon
                 = Files.File_Types.Resolve_Icon
                     (Files.Types.Regular_File_Item,
                      Files.File_Types.Detect_Filetype
                        (Files.File_Types.Default_Classification, Files.Types.Regular_File_Item, "notes.txt"),
                      ""),
                 "it has the icon a listing gives the file");
         Assert (Snapshot.Roots (2).Icon = Files.File_Types.Folder_Icon, "a favorite folder keeps the folder icon");
      end;

      --  The selector's own entries say which favorite is a file.
      declare
         Starred : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Note    : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "note.txt");
         Folder  : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "starred");
         File    : Ada.Text_IO.File_Type;
         Seen    : Natural := 0;
      begin
         Files_Suite.Support.Disk.Reset_Root;
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Note);
         Ada.Text_IO.Close (File);
         Ada.Directories.Create_Directory (Folder);
         Files.Settings.Path_References.Toggle_Favorite_Path (Starred, Note);
         Files.Settings.Path_References.Toggle_Favorite_Path (Starred, Folder);
         for Root of Files.Operations.Tree.Root_Entries_With_Favorites (Starred) loop
            if To_String (Root.Path) = Note then
               Assert (Root.Is_File, "a favorite file is listed as a file");
               Seen := Seen + 1;
            elsif To_String (Root.Path) = Folder then
               Assert (not Root.Is_File, "a favorite folder is not");
               Seen := Seen + 1;
            else
               Assert (not Root.Is_File, "no drive or place is a file");
            end if;
         end loop;
         Files_Suite.Support.Assert_Equal (Seen, 2, "both favorites are listed");
      end;
   end Test_Root_Selector_Open_And_Snapshot;

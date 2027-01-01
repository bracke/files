with Files.Commands.Status;
with Files.Items;
with Files.Model.Filtering;
with Files.Operation_Results;
with Files_Suite.Support.Models;
with Files.Types;
with Files.UI_Types;
with Hostkit.Fs;
separate (Files_Suite.Search)
   --  Find Duplicate Files lists the files that hold the same bytes, grouped
   --  and the largest first, and nothing that only looks alike.
   procedure Test_Find_Duplicates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Sort_Field;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "duplicates");
      Nested   : constant String := Join (Dir, "nested");
      Large    : String (1 .. 50_000) := [others => 'd'];
      Model    : Files.Model.Window_Model;

      --  The group a listed file is in; 0 when it is not listed.
      function Group_Of (Name : String; Copies : Positive) return Natural is
      begin
         for Index in 1 .. Files.Model.Visible_Count (Model) loop
            declare
               Item : constant Files.Items.Directory_Item := Files.Model.Visible_Item (Model, Index);
            begin
               if Ada.Strings.Unbounded.To_String (Item.Name) = Name then
                  Files_Suite.Support.Assert_Equal (Item.Found.Copies, Copies, Name & " says how many are alike");
                  return Item.Found.Group;
               end if;
            end;
         end loop;
         return 0;
      end Group_Of;

      procedure Run (Command : Files.Commands.Command_Id) is
         Routed : constant Files.Controller.Controller_Result :=
           Files.Controller.Execute_Non_Settings_Command (Command, Model, Settings);
      begin
         Files_Suite.Support.Assert_Equal
           (Complete_Operation (Model, Settings, Routed.Operation).Status,
            Files.Operation_Results.Operation_Success, "the search runs");
      end Run;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Nested);
      Write_Binary_File (Join (Dir, "large.bin"), Large);
      Write_Binary_File (Join (Nested, "copy of large.bin"), Large);
      --  As long, and alike but for its end.
      Large (Large'Last) := 'e';
      Write_Binary_File (Join (Dir, "nearly.bin"), Large);
      for Name of Files.Types.String_Vectors.Vector'
        [Ada.Strings.Unbounded.To_Unbounded_String ("a.txt"), Ada.Strings.Unbounded.To_Unbounded_String ("b.txt"),
         Ada.Strings.Unbounded.To_Unbounded_String ("c.txt")]
      loop
         Write_Binary_File (Join (Nested, Ada.Strings.Unbounded.To_String (Name)), "same");
      end loop;
      Write_Binary_File (Join (Dir, "other.txt"), "emas");
      Write_Binary_File (Join (Dir, "empty 1"), "");
      Write_Binary_File (Join (Dir, "empty 2"), "");
      Write_Binary_File (Join (Dir, "linked.txt"), "one file");
      if not Hostkit.Fs.Create_Hard_Link (Join (Dir, "linked.txt"), Join (Dir, "link.txt")) then
         Files_Suite.Support.Disk.Link_Not_Made ("Test_Find_Duplicates");
      end if;

      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Find_Duplicates_Command, Model),
              "a folder can be searched for duplicates");
      Run (Files.Commands.Find_Duplicates_Command);
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "they are shown as results");
      Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 5, "only the files with an equal are");
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 5, "and all of them are seen");
      Files_Suite.Support.Assert_Equal (Group_Of ("large.bin", 2), 1, "the largest are the first group");
      Files_Suite.Support.Assert_Equal (Group_Of ("copy of large.bin", 2), 1, "with their copy");
      Files_Suite.Support.Assert_Equal (Group_Of ("b.txt", 3), 2, "the small ones are the next");
      Files_Suite.Support.Assert_Equal (Group_Of ("nearly.bin", 1), 0, "one that differs at its end is none");
      Assert (Files.Model.Visible_Item (Model, 1).Found.Group = 1, "the largest stand first");
      Assert (Files.Model.Sort_Field_Of (Model) = Files.Types.Sort_Size, "as they are sorted by size");

      --  Its words narrow by name, and it is a search of subfolders by itself.
      Files_Suite.Support.Models.Run_Command (Files.Commands.Clear_Filter_Command, Model);
      Await_View (Model, Settings);
      Assert (Files.Model.Sort_Field_Of (Model) = Files.Types.Sort_Name, "the window's own sort comes back");
      Files.Model.Filtering.Set_Filter (Model, ".txt is:duplicate");
      Assert (Files.Model.Filtering.Scope_To_Run (Model) in Files.UI_Types.Search_Contents,
              "typed, it asks for a search");
      Run (Files.Commands.Search_Contents_Command);
      Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 3, "of the names looked for");
   end Test_Find_Duplicates;

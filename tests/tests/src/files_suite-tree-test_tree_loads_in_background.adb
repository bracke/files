with Files.Operations.Tree;
with Files.File_System;
with Files.Application.Tree_Reader;
with Files.Application.Window_Polls;
with Files.Model.Tree_Panel;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
separate (Files_Suite.Tree)
   --  A window reads its tree's children on the worker: an expand only
   --  asks, the node says it is loading and keeps the children it had, and
   --  a later poll attaches the read. A folder made since shows then.
   procedure Test_Tree_Loads_In_Background (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Tree_Dir : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "tree");
      Seeds    : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
      Ignored  : Files.Controller.Controller_Result;
      Owner    : constant Files.Application.Window_Key := 7_001;

      function Names return String is
         Result : Unbounded_String;
      begin
         for R of Files.Model.Tree_Panel.Visible_Rows (Model) loop
            Append (Result, R.Name & (if R.Loading then "*" else "") & ";");
         end loop;
         return To_String (Result);
      end Names;

      --  Poll as the window loop does until the worker's read is in.
      procedure Settle is
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Window_Polls.Poll_Tree_Children (Model, Settings, Owner);
            exit when Files.Model.Tree_Panel.Pending_Load (Model) = 0;
         end loop;
         Assert (Files.Model.Tree_Panel.Pending_Load (Model) = 0, "the worker's read comes in within the poll limit");
      end Settle;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Files_Suite.Support.Disk.Join (Tree_Dir, "old"));
      Seeds.Append
        (Files.Folder_Tree.Entry_Seed'(Path => To_Unbounded_String (Tree_Dir), Name => To_Unbounded_String ("tree")));
      Files.Model.Tree_Panel.Seed (Model, Seeds);
      Files.Model.Tree_Panel.Open (Model);
      Files.Model.Tree_Panel.Load_In_Background (Model);

      Ignored := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Files_Suite.Support.Assert_Equal (Names, "tree*;", "the expand only asks: the node shows it is loading");
      Settle;
      Files_Suite.Support.Assert_Equal (Names, "tree;old;", "the read is attached on a later poll");

      Ada.Directories.Create_Path (Files_Suite.Support.Disk.Join (Tree_Dir, "new"));
      Ignored := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Ignored := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Files_Suite.Support.Assert_Equal
        (Names, "tree*;old;", "expanded again, it shows the children it had while it reads them again");
      Settle;
      Files_Suite.Support.Assert_Equal (Names, "tree;new;old;", "a folder made since shows once read");

      Ada.Directories.Delete_Tree (Tree_Dir);
      Ignored := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Ignored := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Settle;
      Files_Suite.Support.Assert_Equal
        (Names, "tree;new;old;", "a read that fails ends the loading and keeps the children");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.directory.load", "and says the folder could not be read");

      --  A child dropped by its parent's read while its own read is pending:
      --  that read failing frees its slot and says nothing -- the tree no
      --  longer shows the folder it was about.
      declare
         Kids   : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
         Failed : constant Files.File_System.Directory_Load_Result :=
           (Success => False, Error_Key => To_Unbounded_String ("error.directory.load"), others => <>);
         Gone   : Natural := 0;
      begin
         Kids.Append
           (Files.Folder_Tree.Entry_Seed'
              (Path => To_Unbounded_String (Tree_Dir & "/gone"), Name => To_Unbounded_String ("gone")));
         Files.Model.Tree_Panel.Set_Children (Model, 1, Kids);
         for R of Files.Model.Tree_Panel.Visible_Rows (Model) loop
            if R.Name = "gone" then
               Gone := R.Node_Index;
            end if;
         end loop;
         Assert (Gone > 0, "the child is shown");
         Files.Model.Tree_Panel.Request_Children (Model, Gone);
         Files.Model.Tree_Panel.Set_Children (Model, 1, Files.Folder_Tree.Entry_Seed_Vectors.Empty_Vector);
         Files.Model.Set_Error (Model, "");
         Files.Operations.Tree.Apply_Tree_Children (Model, Gone, Failed);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "", "a failed read of a folder the tree dropped says nothing");
         Files.Operations.Tree.Apply_Tree_Children (Model, 1, Failed);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "error.directory.load",
            "a failed read of a folder still shown says why");
      end;

      --  Seeding the tree again makes new nodes: a read asked for an old
      --  one is not theirs, and is dropped.
      Ada.Directories.Create_Path (Tree_Dir);
      Ada.Directories.Create_Path (Files_Suite.Support.Disk.Join (Tree_Dir, ".hidden-child"));
      Ada.Directories.Create_Path (Files_Suite.Support.Disk.Join (Tree_Dir, "shown-child"));
      Files.Model.Tree_Panel.Seed (Model, Seeds);
      Ignored := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Assert (Files.Model.Tree_Panel.Pending_Load (Model) /= 0, "an expand asks for a read");
      Files.Model.Tree_Panel.Seed (Model, Seeds);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Tree_Panel.Pending_Load (Model), 0, "seeding again drops the read asked for the old nodes");

      --  A read asked for with hidden folders left out is not taken once
      --  they are shown: the folder is asked for again, and lists them.
      Ignored := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Files.Application.Window_Polls.Poll_Tree_Children (Model, Settings, Owner);
      declare
         Showing : Files.Settings.Settings_Model := Settings;
      begin
         Showing.Show_Hidden_Files := True;
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Window_Polls.Poll_Tree_Children (Model, Showing, Owner);
            exit when Files.Model.Tree_Panel.Pending_Load (Model) = 0;
         end loop;
         Assert (Files.Model.Tree_Panel.Pending_Load (Model) = 0, "the read asked again comes in");
         Files_Suite.Support.Assert_Equal
           (Names, "tree;.hidden-child;shown-child;",
            "a read made before hidden folders were shown is read again with them");
      end;
      Files.Application.Tree_Reader.Release (Owner);
   exception
      when others =>
         Files.Application.Tree_Reader.Release (Owner);
         raise;
   end Test_Tree_Loads_In_Background;

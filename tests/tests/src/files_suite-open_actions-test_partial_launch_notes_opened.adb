with Files.Model.Recent;
with Files_Suite.Support.Disk;
separate (Files_Suite.Open_Actions)
   --  Opening several files where one launch fails reported the failure but
   --  forgot what the launches before it had opened: none joined the recent
   --  list. Now the failure is still reported, and the paths the launches
   --  before it opened join the list, as they did open.
   procedure Test_Partial_Launch_Notes_Opened (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model   : Files.Model.Window_Model;
      Actions : Files.Desktop_Applications.Open_Action_Vectors.Vector;
      Paths   : Files.Types.String_Vectors.Vector;
      Result  : Files.Operation_Results.Operation_Result;
      Program : constant String := Files_Suite.Support.Disk.No_Op_Executable;
      Missing : constant String := Join (Root, "no-such-start-folder");
      type String_List is array (1 .. 3) of String (1 .. 7);

      function Launch (Path : String; Start_In : String := "") return Files.Settings.Open_Action is
         Action : Files.Settings.Open_Action;
      begin
         Action.Executable := To_Unbounded_String (Program);
         Action.Working_Directory := To_Unbounded_String (Start_In);
         Action.Arguments.Append (To_Unbounded_String (Path));
         return Action;
      end Launch;
   begin
      Reset_Root;
      Files.Model.Initialize (Model, Root, Files.Items.Item_Vectors.Empty_Vector, Root);
      for Name of String_List'("one.txt", "two.txt", "six.txt") loop
         Paths.Append (To_Unbounded_String (Join (Root, Name)));
      end loop;
      Actions.Append (Launch (To_String (Paths (1))));
      Actions.Append (Launch (To_String (Paths (2))));
      --  The third starts in a folder that does not exist, so it cannot start.
      Actions.Append (Launch (To_String (Paths (3)), Start_In => Missing));

      Result := Files.Operations.Opening.Testing.Launch_Open_Actions (Model, Actions, Paths);
      Assert (Result.Status = Files.Operation_Results.Operation_Failed, "the launch that cannot start is reported");
      Files_Suite.Support.Assert_Equal (To_String (Result.Path), To_String (Paths (3)), "naming its path");
      declare
         Opened : constant Files.Types.String_Vectors.Vector := Files.Model.Recent.Take_Recent_Opens (Model);
      begin
         Files_Suite.Support.Assert_Equal (Natural (Opened.Length), 2, "the two that started join the recent list");
         Assert (To_String (Opened (1)) = To_String (Paths (1)) and then To_String (Opened (2)) = To_String (Paths (2)),
                 "in the order they opened, without the one that failed");
      end;
      Reset_Root;
   end Test_Partial_Launch_Notes_Opened;

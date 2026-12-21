with Ada.Containers;
with Files.Model.Recent;
separate (Files.Operations.Opening)
function Launch_Open_Actions
  (Model   : in out Files.Model.Window_Model;
   Actions : Files.Desktop_Applications.Open_Action_Vectors.Vector;
   Paths   : Files.Types.String_Vectors.Vector)
   return Operation_Result
is
   --  The path Actions (Index) opens, as a failure names it.
   function Path_Of (Index : Positive) return String is
     (if Paths.Is_Empty then ""
      elsif Natural (Paths.Length) = Natural (Actions.Length) then To_String (Paths (Index))
      else To_String (Paths.First_Element));

   --  The last part of Path, as the bar names what was opened.
   function Leaf (Path : String) return String is
   begin
      for Index in reverse Path'Range loop
         if (Path (Index) = '/' or else Path (Index) = '\') and then Index < Path'Last then
            return Path (Index + 1 .. Path'Last);
         end if;
      end loop;
      return Path;
   end Leaf;

   function Count_Image (Count : Ada.Containers.Count_Type) return String is
      Image : constant String := Natural'Image (Natural (Count) - 1);
   begin
      return Image (Image'First + 1 .. Image'Last);
   end Count_Image;

   First_Exit_Status : Integer := 0;
begin
   --  Every executable is checked before any is started.
   for Index in Actions.First_Index .. Actions.Last_Index loop
      if not Open_Action_Executable_Is_Available (Actions (Index)) then
         Files.Model.Set_Error (Model, "error.open_action.executable_missing");
         return
           Make_Result
             (Operation_Failed,
              "error.open_action.executable_missing",
              Path_Of (Index),
              Actions (Index),
              Attempted => False,
              Found     => False);
      end if;
   end loop;

   for Index in Actions.First_Index .. Actions.Last_Index loop
      declare
         Exit_Status : Integer := 0;
         Failure_Key : Unbounded_String;
         --  Detached: Spawn_OK says whether the launch (or the wrapper
         --  shell of a system-fallback handler) started, not how the
         --  application ends.
         Spawn_OK    : constant Boolean :=
           Execute_Open_Action (Actions (Index), Exit_Status, Failure_Key, Detach => True);
         --  "Path too long" when that is why, not "failed to execute".
         Error_Key   : constant String :=
           (if Length (Failure_Key) > 0 then To_String (Failure_Key) else "error.open_action.execution");
      begin
         if not Spawn_OK then
            --  Those already started did open: they join the recent list
            --  all the same, and the failure names the one that did not.
            --  (One action opening every path started none of them.)
            if Natural (Paths.Length) = Natural (Actions.Length) then
               for Opened in Actions.First_Index .. Index - 1 loop
                  Files.Model.Recent.Note_Recent_Open (Model, To_String (Paths (Opened)));
               end loop;
            end if;
            Files.Model.Set_Error (Model, Error_Key);
            return
              Make_Result
                (Operation_Failed,
                 Error_Key,
                 Path_Of (Index),
                 Actions (Index),
                 Attempted   => True,
                 Found       => True,
                 Exit_Known  => False,
                 Exit_Status => Exit_Status);
         end if;
         if Index = Actions.First_Index then
            First_Exit_Status := Exit_Status;
         end if;
      end;
   end loop;

   --  All started: what they opened joins the recent list, freshest last.
   for Path of Paths loop
      Files.Model.Recent.Note_Recent_Open (Model, To_String (Path));
   end loop;
   Files.Model.Set_Error (Model, "");
   --  Started is not shown: the bar says so until the application can.
   Files.Model.Note_Launch
     (Model,
      (if Paths.Is_Empty then ""
       elsif Natural (Paths.Length) = 1 then Leaf (To_String (Paths.First_Element))
       else Leaf (To_String (Paths.First_Element)) & " +" & Count_Image (Paths.Length)));
   return
     Make_Result
       (Operation_Action_Executed,
        Path        => Path_Of (Actions.First_Index),
        Action      => Actions.First_Element,
        Attempted   => True,
        Found       => True,
        --  Started and let go, so there is no exit status.
        Exit_Known  => False,
        Exit_Status => First_Exit_Status);
end Launch_Open_Actions;

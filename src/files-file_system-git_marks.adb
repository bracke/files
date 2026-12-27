with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;

with Files.Diagnostics;
with Files.File_Identities;
with Files.IO.Fs_Primitives;
with Files.Types;
with Hostkit.Fs;
with Version.Repository;
with Version.Status;

package body Files.File_System.Git_Marks is

   use Ada.Strings.Unbounded;
   use type Files.Types.Git_Mark;

   package Mark_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Files.Types.Git_Mark,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  versionlib keeps caches for the length of a call; one status at a
   --  time, whichever window's listing asks.
   protected Gate is
      entry Seize;
      procedure Release;
   private
      Busy : Boolean := False;
   end Gate;

   protected body Gate is
      entry Seize when not Busy is
      begin
         Busy := True;
      end Seize;

      procedure Release is
      begin
         Busy := False;
      end Release;
   end Gate;

   --  Path with '/' between names, as the status gives its paths.
   function Slashed (Path : String) return String is
      Result : String := Path;
   begin
      for C of Result loop
         if C = '\' then
            C := '/';
         end if;
      end loop;
      return Result;
   end Slashed;

   function Mark_Of (Kind : Version.Status.Change_Kind) return Files.Types.Git_Mark is
     (case Kind is
         when Version.Status.New_File => Files.Types.Git_Added,
         when Version.Status.Ignored_File => Files.Types.Git_Ignored,
         when Version.Status.Unmerged_File | Version.Status.Both_Added_File
            | Version.Status.Deleted_Modified_File | Version.Status.Directory_File_Conflict_File
            | Version.Status.Binary_Conflict_File => Files.Types.Git_Conflicted,
         when others => Files.Types.Git_Modified);

   --  The root of the work tree that holds Folder, or "". A .git holding no
   --  HEAD (an empty folder some sandbox leaves) is no repository to git
   --  either, which looks on above it.
   function Repository_Root (Folder : String) return String is
   begin
      declare
         Root  : constant String := Version.Repository.Work_Tree_Root_Of (Folder);
         Above : constant String := (if Root = "" then "" else Files.IO.Fs_Primitives.Parent_Text (Root));
      begin
         if Root = ""
           --  refusal-safe: a HEAD that cannot be seen only leaves items unmarked.
           or else Files.IO.Fs_Primitives.Entry_Exists
                     (Hostkit.Fs.Join (Version.Repository.Resolve_Git_Dir (Root), "HEAD"))
         then
            return Root;
         end if;
         return (if Above = "" or else Above = Root then "" else Repository_Root (Above));
      end;
   exception
      when Failure : others =>
         --  A .git that cannot be read leaves the folder unmarked.
         Files.Diagnostics.Note (Failure, "Files.File_System.Git_Marks");
         return "";
   end Repository_Root;

   --  The status of the work tree whose root is Root, read under the gate.
   function Status_At (Root : String) return Version.Status.Status_Result is
   begin
      Gate.Seize;
      declare
         Status : constant Version.Status.Status_Result :=
           Version.Status.Status_Of (Version.Repository.Open_At (Root), With_Ignored => True);
      begin
         Gate.Release;
         return Status;
      end;
   exception
      when others =>
         Gate.Release;
         raise;
   end Status_At;

   procedure Mark (Items : in out Files.Items.Item_Vectors.Vector; Folder : String) is
      Root : constant String := Repository_Root (Folder);
   begin
      if Root'Length = 0 or else Items.Is_Empty then
         return;
      end if;
      declare
         Here     : constant String := Slashed (Folder);
         Top      : constant String := Slashed (Root);
         --  Folder's path inside the work tree, "" at its root.
         Inside   : constant String :=
           (if Here'Length > Top'Length and then Here (Here'First .. Here'First + Top'Length - 1) = Top
            then Here (Here'First + Top'Length .. Here'Last)
            else "");
         Relative : constant String :=
           (if Inside'Length > 0 and then Inside (Inside'First) = '/'
            then Inside (Inside'First + 1 .. Inside'Last) else Inside);
         Prefix   : constant String := (if Relative = "" then "" else Relative & "/");
         Marks    : Mark_Maps.Map;
         --  The mark of a whole folder above Folder (an untracked or ignored
         --  folder, which the status gives as one path), for all it holds.
         Above    : Files.Types.Git_Mark := Files.Types.No_Git_Mark;

         procedure Note (Path : String; Mark : Files.Types.Git_Mark) is
         begin
            if Path'Length > Prefix'Length
              and then Path (Path'First .. Path'First + Prefix'Length - 1) = Prefix
            then
               declare
                  Rest  : constant String := Path (Path'First + Prefix'Length .. Path'Last);
                  Slash : Natural := 0;
               begin
                  for Index in Rest'Range loop
                     if Rest (Index) = '/' then
                        Slash := Index;
                        exit;
                     end if;
                  end loop;
                  declare
                     Name  : constant String := (if Slash = 0 then Rest else Rest (Rest'First .. Slash - 1));
                     Whole : constant Boolean := Slash = 0 or else Slash = Rest'Last;
                  begin
                     --  What lies deeper marks its folder, except an ignored
                     --  file: a folder of sources is not ignored for its
                     --  ignored build output.
                     if Name'Length > 0 and then (Whole or else Mark /= Files.Types.Git_Ignored) then
                        if not Marks.Contains (Name) then
                           Marks.Insert (Name, Mark);
                        elsif Marks.Element (Name) < Mark then
                           Marks.Replace (Name, Mark);
                        end if;
                     end if;
                  end;
               end;
            elsif Path'Length > 0 and then Path (Path'Last) = '/' and then Path'Length <= Prefix'Length
              and then Prefix (Prefix'First .. Prefix'First + Path'Length - 1) = Path
            then
               Above := Files.Types.Git_Mark'Max (Above, Mark);
            end if;
         end Note;

         procedure Note_All (Changes : Version.Status.File_Change_Vectors.Vector) is
         begin
            for Change of Changes loop
               Note (To_String (Change.Path), Mark_Of (Change.Kind));
            end loop;
         end Note_All;
      begin
         --  The repository's own folder is not in its work tree.
         if Relative = ".git"
           or else (Relative'Length > 5 and then Relative (Relative'First .. Relative'First + 4) = ".git/")
         then
            return;
         end if;
         declare
            Status : constant Version.Status.Status_Result := Status_At (Root);
         begin
            Note_All (Status.Changes);
            Note_All (Status.Staged);
            for Change of Status.Untracked loop
               Note (To_String (Change.Path), Files.Types.Git_Untracked);
            end loop;
            for Change of Status.Ignored loop
               Note (To_String (Change.Path), Files.Types.Git_Ignored);
            end loop;
            Note_All (Status.Conflicted);
         end;
         for Item of Items loop
            declare
               Name : constant String := To_String (Item.Name);
               Own  : constant Files.Types.Git_Mark :=
                 (if Marks.Contains (Name) then Marks.Element (Name) else Files.Types.No_Git_Mark);
            begin
               Item.Git := Files.Types.Git_Mark'Max (Own, Above);
            end;
         end loop;
      end;
   exception
      when Failure : others =>
         --  A repository that cannot be read leaves the folder unmarked.
         Files.Diagnostics.Note (Failure, "Files.File_System.Git_Marks");
   end Mark;

   function State_Of (Folder : String) return String is
      Root : constant String := Repository_Root (Folder);
   begin
      if Root'Length = 0 then
         return "";
      end if;
      declare
         Git : constant String := Version.Repository.Resolve_Git_Dir (Root);

         function Part (Path : String) return String is (ASCII.LF & Files.File_Identities.Revision (Path));
      begin
         return Folder & Part (Hostkit.Fs.Join (Git, "index")) & Part (Hostkit.Fs.Join (Git, "HEAD"))
           & Part (Hostkit.Fs.Join (Hostkit.Fs.Join (Git, "logs"), "HEAD"));
      end;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.File_System.Git_Marks");
         return "";
   end State_Of;

end Files.File_System.Git_Marks;

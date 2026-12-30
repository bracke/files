with Ada.Directories;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Project_Tools.Processes;

package body Sibling_Pins is

   use Ada.Strings.Unbounded;
   use Ada.Text_IO;

   package Processes renames Project_Tools.Processes;

   Marker : constant String := "clone_at ";

   Git_Failed : exception;

   --  What git prints for Arguments in a checkout's Directory.
   --  Git_Failed when it does not succeed.
   function Git (Directory : String; Arguments : Processes.Argument_Items) return String is
      Answer : constant Processes.Captured_Process :=
        Processes.Capture
          (Label   => "git in " & Directory,
           Dir     => Directory,
           Program => Processes.Locate_Command ("git"),
           Args    => Processes.Arguments (Arguments));
   begin
      if Answer.Status /= 0 then
         raise Git_Failed with "git " & To_String (Arguments (Arguments'First)) & " failed";
      end if;
      return Ada.Strings.Fixed.Trim
        (To_String (Answer.Output),
         Left  => Ada.Strings.Maps.To_Set (" "),
         Right => Ada.Strings.Maps.To_Set (" " & ASCII.CR & ASCII.LF));
   end Git;

   --  Compare the revision CI builds Project at with the newest pushed one of
   --  the checkout in Directory, and count it in Totals.
   procedure Compare (Directory, Project, Revision : String; Totals : in out Outcome) is
      function A (Value : String) return Unbounded_String renames Processes.Argument;

      Newest : constant String := "@{upstream}";
   begin
      if Processes.Locate_Command ("git") = "" then
         raise Git_Failed with "no git";
      end if;
      if not Ada.Directories.Exists (Ada.Directories.Compose (Directory, ".git")) then
         raise Git_Failed with "no checkout beside this one";
      end if;
      declare
         --  First, as it fails without a branch to follow (CI's own clones):
         --  nothing is fetched for those.
         Branch   : constant String :=
           Git (Directory, [A ("rev-parse"), A ("--abbrev-ref"), A (Newest)]);
         Fetched  : constant String := Git (Directory, [A ("fetch"), A ("--quiet")]);
         Behind   : constant String :=
           Git (Directory, [A ("rev-list"), A ("--count"), A (Revision & ".." & Newest)]);
         Beside   : constant String :=
           Git (Directory, [A ("rev-list"), A ("--count"), A (Newest & ".." & Revision)]);
         Unpushed : constant String :=
           Git (Directory, [A ("rev-list"), A ("--count"), A (Newest & "..HEAD")]);
         Pushed   : constant String := Git (Directory, [A ("rev-parse"), A ("--short"), A (Newest)]);
         pragma Unreferenced (Fetched);
      begin
         Totals.Compared := Totals.Compared + 1;
         if Behind /= "0" then
            Totals.Outdated := Totals.Outdated + 1;
            Put_Line
              (Project & ": " & Revision (Revision'First .. Revision'First + 6) & " is " & Behind
               & " behind " & Pushed & " (" & Branch & ")");
         end if;
         if Beside /= "0" then
            Put_Line (Project & ": CI's revision has " & Beside & " not on " & Branch);
         end if;
         if Unpushed /= "0" then
            Put_Line (Project & ": " & Unpushed & " not pushed yet");
         end if;
      end;
   exception
      when Failure : Git_Failed =>
         Totals.Unanswered := Totals.Unanswered + 1;
         Put_Line (Project & ": not compared, " & Ada.Exceptions.Exception_Message (Failure));
   end Compare;

   function Report (Root : String) return Outcome is
      Siblings : constant String := Ada.Directories.Containing_Directory (Ada.Directories.Full_Name (Root));
      Workflow : File_Type;
      Totals   : Outcome;
   begin
      Open (Workflow, In_File, Root & "/.github/workflows/ci.yml");
      while not End_Of_File (Workflow) loop
         declare
            Line  : constant String := Ada.Strings.Fixed.Trim (Get_Line (Workflow), Ada.Strings.Both);
            Space : constant Natural :=
              (if Ada.Strings.Fixed.Index (Line, Marker) = Line'First
               then Ada.Strings.Fixed.Index (Line, " ", Line'First + Marker'Length)
               else 0);
         begin
            --  A whole revision, 40 digits, after the name.
            if Space /= 0 and then Line'Last - Space = 40 then
               declare
                  Project : constant String := Line (Line'First + Marker'Length .. Space - 1);
               begin
                  Compare
                    (Ada.Directories.Compose (Siblings, Project), Project, Line (Space + 1 .. Line'Last), Totals);
               end;
            end if;
         end;
      end loop;
      Close (Workflow);

      Put_Line
        ("sibling revisions:" & Totals.Compared'Image & " compared,"
         & Totals.Outdated'Image & " outdated," & Totals.Unanswered'Image & " not compared");
      return Totals;
   end Report;

end Sibling_Pins;
